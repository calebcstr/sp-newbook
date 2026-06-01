// GoodNotes-style PDF viewer with stroke-based annotation layer

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../../../../data/models/document_model.dart';
import '../../../../data/repositories/document_repository.dart';

// ── Theme ─────────────────────────────────────────────────────────────────────
const _kMaroon     = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kGold       = Color(0xFFD4A847);
const _kOffWhite   = Color(0xFFF2F0EF);

// ── Fixed logical page size (A4 ratio, same as notebook) ──────────────────────
const double _kPageW = 800.0;
const double _kPageH = 1131.0;

// ── Stroke model ──────────────────────────────────────────────────────────────
class DocStroke {
  final List<Offset> points;
  final Color color;
  final double width;
  final bool erase;

  DocStroke({
    required this.points,
    required this.color,
    required this.width,
    this.erase = false,
  });

  Map<String, dynamic> toJson() => {
    'points': points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
    'color': color.toARGB32(),
    'width': width,
    'erase': erase,
  };

  factory DocStroke.fromJson(Map<String, dynamic> json) => DocStroke(
    points: (json['points'] as List)
        .map((p) => Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()))
        .toList(),
    color: Color(json['color'] as int),
    width: (json['width'] as num).toDouble(),
    erase: json['erase'] ?? false,
  );
}

// ── Stroke painter ────────────────────────────────────────────────────────────
class _StrokePainter extends CustomPainter {
  final List<DocStroke> strokes;
  _StrokePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    // saveLayer isolates the annotation layer so BlendMode.clear
    // erases only strokes within this layer, not the PDF background.
    canvas.saveLayer(Rect.fromLTWH(0, 0, size.width, size.height), Paint());

    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s.erase ? s.width * 4 : s.width
        ..blendMode = s.erase ? BlendMode.clear : BlendMode.srcOver;
      if (!s.erase) paint.color = s.color;

      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (int i = 1; i < s.points.length; i++) {
        final prev = s.points[i - 1];
        final curr = s.points[i];
        path.quadraticBezierTo(
          prev.dx, prev.dy,
          (prev.dx + curr.dx) / 2,
          (prev.dy + curr.dy) / 2,
        );
      }
      canvas.drawPath(path, paint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

// ── Draw tool ─────────────────────────────────────────────────────────────────
enum _DrawTool { view, pen, highlight, erase }

// ── Screen ────────────────────────────────────────────────────────────────────
class DocumentViewerScreen extends StatefulWidget {
  final DocumentModel document;
  const DocumentViewerScreen({super.key, required this.document});

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  final _repository = DocumentRepository();
  final _pdfKey     = GlobalKey<SfPdfViewerState>();
  final _pdfCtrl    = PdfViewerController();
  final _repaintKey = GlobalKey();

  // ── Annotation state ──────────────────────────────────────────────────────
  bool       _showToolbar = false;
  _DrawTool  _tool = _DrawTool.view;
  Color  _color  = Colors.red;
  Color  _highlightColor = const Color(0xFFFFEB3B);
  double _width  = 4.0;
  bool   _showColorPicker = false;
  bool   _isSaving = false;
  Timer? _autoSaveTimer;

  List<DocStroke> _strokes = [];
  DocStroke?      _currentStroke;
  bool _isDirty = false;

  // ── Document state ────────────────────────────────────────────────────────
  int     _currentPage  = 0;   // 0-based
  int     _totalPages   = 1;
  bool    _isStarred    = false;
  String? _resolvedPath;        // full path resolved from stored filename

  // ── Viewport transform (identical pattern to notebook editor) ────────────
  double _scale = 1.0;
  Offset _pan   = Offset.zero;
  Size   _lastViewSize = Size.zero;

  final Map<int, Offset> _pointers = {};
  double _scaleAtPinch  = 1.0;
  Offset _panAtPinch    = Offset.zero;
  Offset _pinchMid0     = Offset.zero;
  double _pinchDist0    = 1.0;

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _isStarred = widget.document.isStarred;
    _resolvePath();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPage(0));
  }

  Future<void> _resolvePath() async {
    final path = await _repository.resolveLocalPath(widget.document.localPath);
    if (mounted) setState(() => _resolvedPath = path);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _repository.saveAnnotations(
      widget.document.id, _currentPage,
      _strokes.map((s) => s.toJson()).toList(),
    );
    super.dispose();
  }

  // ── Fit helpers ───────────────────────────────────────────────────────────
  double _fitScale(Size v) => min(v.width / _kPageW, v.height / _kPageH);

  void _fitToView(Size v) {
    final s = _fitScale(v);
    _scale = s;
    _pan   = Offset((v.width - _kPageW * s) / 2, (v.height - _kPageH * s) / 2);
  }

  Offset _clampPan(Offset pan, double scale, Size v) {
    const edge = 80.0;
    return Offset(
      pan.dx.clamp(edge - _kPageW * scale, v.width  - edge),
      pan.dy.clamp(edge - _kPageH * scale, v.height - edge),
    );
  }

  Offset _toPage(Offset pt) => (pt - _pan) / _scale;

  bool _isStylus(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus ||
      e.kind == PointerDeviceKind.invertedStylus;

  // ── Pointer handlers ──────────────────────────────────────────────────────
  void _onPointerDown(PointerDownEvent e, Size v) {
    _pointers[e.pointer] = e.localPosition;

    if (_pointers.length == 1 && _tool != _DrawTool.view && _isStylus(e)) {
      // Stylus with active tool → start a stroke.
      // Flipping the Apple Pencil forces erase regardless of selected tool.
      final forceErase = e.kind == PointerDeviceKind.invertedStylus;
      final p = _toPage(e.localPosition);
      if (p.dx >= 0 && p.dx <= _kPageW && p.dy >= 0 && p.dy <= _kPageH) {
        setState(() {
          _currentStroke = DocStroke(
            points: [p],
            color: _tool == _DrawTool.highlight
                ? _highlightColor.withValues(alpha: 0.4)
                : _color,
            width: _tool == _DrawTool.highlight ? _width * 4 : _width,
            erase: forceErase || _tool == _DrawTool.erase,
          );
        });
      }
    } else if (_pointers.length == 2) {
      setState(() => _currentStroke = null);
      final pts = _pointers.values.toList();
      _pinchMid0    = (pts[0] + pts[1]) / 2;
      _pinchDist0   = (pts[1] - pts[0]).distance.clamp(1.0, double.infinity);
      _scaleAtPinch = _scale;
      _panAtPinch   = _pan;
    }
  }

  void _onPointerMove(PointerMoveEvent e, Size v) {
    final prev = _pointers[e.pointer];
    _pointers[e.pointer] = e.localPosition;

    if (_pointers.length == 1) {
      if (_isStylus(e) && _tool != _DrawTool.view && _currentStroke != null) {
        // Stylus annotating
        final p = _toPage(e.localPosition);
        setState(() => _currentStroke!.points.add(p));
      } else if (!_isStylus(e) && prev != null) {
        // Finger always pans, regardless of annotation mode
        final delta = e.localPosition - prev;
        setState(() => _pan = _clampPan(_pan + delta, _scale, v));
      }
    } else if (_pointers.length >= 2) {
      final pts  = _pointers.values.toList();
      final mid  = (pts[0] + pts[1]) / 2;
      final dist = (pts[1] - pts[0]).distance.clamp(1.0, double.infinity);

      final minS   = _fitScale(v) * 0.9;
      final newS   = (_scaleAtPinch * dist / _pinchDist0).clamp(minS, 8.0);
      final factor = newS / _scaleAtPinch;

      var newPan = _pinchMid0 - (_pinchMid0 - _panAtPinch) * factor + (mid - _pinchMid0);
      newPan = _clampPan(newPan, newS, v);

      setState(() { _scale = newS; _pan = newPan; });
    }
  }

  void _onPointerUp(PointerUpEvent e, Size v) {
    _pointers.remove(e.pointer);
    if (_pointers.isEmpty && _currentStroke != null) {
      if (_currentStroke!.points.length > 1) {
        _strokes.add(_currentStroke!);
        _isDirty = true;
        _scheduleSave();
      }
      setState(() => _currentStroke = null);
    }
  }

  void _onPointerCancel(PointerCancelEvent e, Size v) {
    _pointers.remove(e.pointer);
    setState(() => _currentStroke = null);
  }

  // ── Persistence ───────────────────────────────────────────────────────────
  void _scheduleSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), _save);
  }

  Future<void> _save() async {
    if (_isSaving || !_isDirty) return;
    _isDirty = false;
    if (mounted) setState(() => _isSaving = true);
    try {
      await _repository.saveAnnotations(
        widget.document.id, _currentPage,
        _strokes.map((s) => s.toJson()).toList(),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _loadPage(int index) async {
    final data = await _repository.loadAnnotations(widget.document.id, index);
    if (mounted) {
      setState(() => _strokes = data.map((e) => DocStroke.fromJson(e)).toList());
    }
  }

  Future<void> _switchPage(int i) async {
    await _save();
    _pdfCtrl.jumpToPage(i + 1); // SfPdfViewer is 1-based
    setState(() {
      _currentPage = i;
      _strokes.clear();
      _currentStroke = null;
    });
    await _loadPage(i);
  }

  // ── Delete ────────────────────────────────────────────────────────────────

  // ── Export ────────────────────────────────────────────────────────────────
  Future<Uint8List?> _renderStrokesToPng(List<DocStroke> strokes) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      const Rect.fromLTWH(0, 0, _kPageW, _kPageH),
    );
    _StrokePainter(strokes).paint(canvas, const Size(_kPageW, _kPageH));
    final picture = recorder.endRecording();
    final image = await picture.toImage(_kPageW.toInt(), _kPageH.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _export() async {
    await _save();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Exporting annotated PDF…'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ));
    }

    try {
      final pdfBytes = await File(_resolvedPath!).readAsBytes();
      final sfDoc = sf.PdfDocument(inputBytes: pdfBytes);

      for (int pageIndex = 0; pageIndex < _totalPages; pageIndex++) {
        final strokeData = await _repository.loadAnnotations(widget.document.id, pageIndex);
        if (strokeData.isEmpty) continue;

        final strokes = strokeData.map((e) => DocStroke.fromJson(e)).toList();
        final pngBytes = await _renderStrokesToPng(strokes);
        if (pngBytes == null) continue;

        final sfPage = sfDoc.pages[pageIndex];
        sfPage.graphics.drawImage(
          sf.PdfBitmap(pngBytes),
          Rect.fromLTWH(0, 0, sfPage.size.width, sfPage.size.height),
        );
      }

      final outBytes = Uint8List.fromList(sfDoc.saveSync());
      sfDoc.dispose();

      final dir = await getApplicationDocumentsDirectory();
      final exportDir = Directory('${dir.path}/exported_pdfs');
      await exportDir.create(recursive: true);

      final outFile = File('${exportDir.path}/${widget.document.title}_annotated.pdf');
      await outFile.writeAsBytes(outBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Saved to ${outFile.path}'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Export failed: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.redAccent,
        ));
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF222222),
      body: Column(
        children: [
          _buildAppBar(),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              final viewSize = Size(constraints.maxWidth, constraints.maxHeight);

              // Compute fit values for this frame so the first render is
              // already at the correct zoom-out level, no flash.
              final double renderScale;
              final Offset renderPan;
              if (_lastViewSize == Size.zero) {
                final s = _fitScale(viewSize);
                renderScale = s;
                renderPan = Offset(
                  (viewSize.width  - _kPageW * s) / 2,
                  (viewSize.height - _kPageH * s) / 2,
                );
              } else {
                renderScale = _scale;
                renderPan   = _pan;
              }

              if (viewSize != _lastViewSize) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  setState(() {
                    _fitToView(viewSize);
                    _lastViewSize = viewSize;
                    _currentStroke = null;
                    _pointers.clear();
                  });
                });
              }

              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown:   (e) => _onPointerDown(e, viewSize),
                onPointerMove:   (e) => _onPointerMove(e, viewSize),
                onPointerUp:     (e) => _onPointerUp(e, viewSize),
                onPointerCancel: (e) => _onPointerCancel(e, viewSize),
                onPointerSignal: (e) {
                  if (e is PointerScrollEvent) {
                    final factor = e.scrollDelta.dy < 0 ? 1.08 : 0.92;
                    final minS   = _fitScale(viewSize) * 0.9;
                    final newS   = (_scale * factor).clamp(minS, 8.0);
                    var newPan   = e.localPosition -
                        (e.localPosition - _pan) * (newS / _scale);
                    newPan = _clampPan(newPan, newS, viewSize);
                    setState(() { _scale = newS; _pan = newPan; });
                  }
                },
                child: Stack(
                  children: [
                    // Dark surround
                    Positioned.fill(child: Container(color: _kOffWhite)),

                    // ── PDF page + annotation canvas ─────────────────────────
                    Positioned(
                      left: renderPan.dx,
                      top:  renderPan.dy,
                      child: Transform.scale(
                        scale: renderScale,
                        alignment: Alignment.topLeft,
                        child: RepaintBoundary(
                          key: _repaintKey,
                          child: SizedBox(
                            width:  _kPageW,
                            height: _kPageH,
                            child: ClipRect(
                              child: Stack(
                                children: [
                                  // White page background
                                  Positioned.fill(
                                    child: Container(color: Colors.white),
                                  ),
                                  // PDF — touch events handled by outer Listener
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: _resolvedPath == null
                                          ? const Center(
                                              child: CircularProgressIndicator(
                                                  color: _kGold))
                                          : SfPdfViewer.file(
                                              File(_resolvedPath!),
                                              key: _pdfKey,
                                              controller: _pdfCtrl,
                                              pageLayoutMode:
                                                  PdfPageLayoutMode.single,
                                              enableDoubleTapZooming: false,
                                              canShowScrollHead: false,
                                              canShowScrollStatus: false,
                                              initialZoomLevel: 1.0,
                                              onDocumentLoaded: (_) {
                                                if (mounted) {
                                                  setState(() => _totalPages =
                                                      _pdfCtrl.pageCount);
                                                }
                                              },
                                            ),
                                    ),
                                  ),
                                  // Annotation strokes
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _StrokePainter([
                                        ..._strokes,
                                        if (_currentStroke != null) _currentStroke!,
                                      ]),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ── Annotation toolbar ──
                    if (_showToolbar)
                      Positioned(
                        top: 12, left: 0, right: 0,
                        child: Center(child: _buildAnnotationToolbar()),
                      ),
                    // ── Color picker popup ──
                    if (_showToolbar && _showColorPicker)
                      Positioned(
                        top: 68, left: 0, right: 0,
                        child: Center(child: _buildColorPicker()),
                      ),
                  ],
                ),
              );
            }),
          ),
          _buildPageBar(),
        ],
      ),
    );
  }

  // ── App bar ───────────────────────────────────────────────────────────────
  Widget _buildAppBar() {
    return Container(
      color: _kMaroon,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top,
        left: 8, right: 16, bottom: 8,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Title always centered
          Padding(
            padding: const EdgeInsets.only(left: 150, right: 150),
            child: Text(
              widget.document.title,
              style: GoogleFonts.dmSans(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
          // Left buttons
          Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, size: 30, color: Colors.white),
                  onPressed: () async {
                    _autoSaveTimer?.cancel();
                    await _save();
                    if (mounted) Navigator.pop(context);
                  },
                ),
                IconButton(
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedDownload01, size: 30, color: Colors.white),
                  onPressed: _export,
                ),
              ],
            ),
          ),
          // Right buttons
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isSaving)
                  const SizedBox(
                    width: 14, height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
                  ),
                IconButton(
                  icon: Icon(
                    _isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 30,
                    color: Colors.white,
                  ),
                  onPressed: () async {
                    final wasStarred = _isStarred;
                    setState(() => _isStarred = !_isStarred);
                    await _repository.toggleStar(
                      widget.document.copyWith(isStarred: wasStarred),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.undo_rounded, color: Colors.white, size: 30),
                  onPressed: () {
                    if (_strokes.isNotEmpty) {
                      setState(() => _strokes.removeLast());
                      _isDirty = true;
                      _scheduleSave();
                    }
                  },
                ),
                IconButton(
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedPaintBoard,
                    size: 30,
                    color: _showToolbar ? _kGold : Colors.white,
                  ),
                  tooltip: _showToolbar ? 'Hide toolbar' : 'Show toolbar',
                  onPressed: () => setState(() => _showToolbar = !_showToolbar),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Annotation toolbar ────────────────────────────────────────────────────
  Widget _buildAnnotationToolbar() {
    final activeColor = _tool == _DrawTool.highlight ? _highlightColor : _color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _kMaroonDark.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(40),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pen
          _ToolBtn(
            icon: HugeIcon(icon: HugeIcons.strokeRoundedPencil, size: 20, color: Colors.white),
            active: _tool == _DrawTool.pen,
            onTap: () => setState(() {
              _tool = _tool == _DrawTool.pen ? _DrawTool.view : _DrawTool.pen;
              _showColorPicker = false;
            }),
          ),
          const SizedBox(width: 8),
          // Highlighter
          _ToolBtn(
            icon: HugeIcon(icon: HugeIcons.strokeRoundedHighlighter, size: 20, color: Colors.white),
            active: _tool == _DrawTool.highlight,
            onTap: () => setState(() {
              _tool = _tool == _DrawTool.highlight ? _DrawTool.view : _DrawTool.highlight;
              _showColorPicker = false;
            }),
          ),
          const SizedBox(width: 8),
          // Eraser
          _ToolBtn(
            icon: HugeIcon(icon: HugeIcons.strokeRoundedEraser, size: 20, color: Colors.white),
            active: _tool == _DrawTool.erase,
            onTap: () => setState(() {
              _tool = _tool == _DrawTool.erase ? _DrawTool.view : _DrawTool.erase;
              _showColorPicker = false;
            }),
          ),
          const SizedBox(width: 12),
          // Stroke widths
          for (final w in [2.0, 4.0, 8.0]) ...[
            GestureDetector(
              onTap: () => setState(() => _width = w),
              child: Container(
                width: 28, height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _width == w ? _kGold.withValues(alpha: 0.2) : Colors.transparent,
                ),
                child: Container(
                  width:  w == 2.0 ? 2 : w == 4.0 ? 4 : 7,
                  height: w == 2.0 ? 2 : w == 4.0 ? 4 : 7,
                  decoration: BoxDecoration(
                    color: _width == w ? _kGold : Colors.white60,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 8),
          // Color indicator button
          GestureDetector(
            onTap: () => setState(() => _showColorPicker = !_showColorPicker),
            child: Container(
              width: 26, height: 26,
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _showColorPicker ? _kGold : Colors.white54,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Color picker popup ────────────────────────────────────────────────────
  Widget _buildColorPicker() {
    final penColors = [Colors.black, Colors.white, Colors.blue, Colors.red, Colors.green, Colors.orange];
    final highlightColors = [
      const Color(0xFFFFEB3B),
      const Color(0xFF69F0AE),
      const Color(0xFF40C4FF),
      const Color(0xFFFF80AB),
      const Color(0xFFFFAB40),
    ];
    final colors = _tool == _DrawTool.highlight ? highlightColors : penColors;
    final current = _tool == _DrawTool.highlight ? _highlightColor : _color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: _kMaroonDark.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(40),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in colors) ...[
            GestureDetector(
              onTap: () => setState(() {
                if (_tool == _DrawTool.highlight) {
                  _highlightColor = c;
                } else {
                  _color = c;
                  if (_tool == _DrawTool.view) _tool = _DrawTool.pen;
                }
                _showColorPicker = false;
              }),
              child: Container(
                width: 24, height: 24,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: current == c ? _kGold : Colors.white24,
                    width: 2,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  // ── Page bar ──────────────────────────────────────────────────────────────
  Widget _buildPageBar() {
    return Container(
      color: _kMaroon,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
            onPressed: _currentPage > 0 ? () => _switchPage(_currentPage - 1) : null,
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_totalPages, (i) {
                  final active = i == _currentPage;
                  return GestureDetector(
                    onTap: () => _switchPage(i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 34, height: 34,
                      decoration: BoxDecoration(
                        color: active ? _kGold : Colors.white12,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: active ? _kMaroon : Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
            onPressed: _currentPage < _totalPages - 1
                ? () => _switchPage(_currentPage + 1)
                : null,
          ),
          Text(
            '${_currentPage + 1} / $_totalPages',
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ── Tool button ───────────────────────────────────────────────────────────────
class _ToolBtn extends StatelessWidget {
  final Widget icon;
  final bool active;
  final VoidCallback onTap;
  const _ToolBtn({required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFD4A847).withValues(alpha: 0.25)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: icon,
      ),
    );
  }
}
