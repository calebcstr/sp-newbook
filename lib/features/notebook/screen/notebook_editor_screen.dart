// FULL NOTEBOOK EDITOR — GoodNotes-style canvas (stroke-based)

import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../../../../data/models/notebook_model.dart';
import '../../../../data/repositories/notebook_repository.dart';

// ── Theme ─────────────────────────────────────────────────────────────────────
const _kMaroon    = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kGold      = Color(0xFFD4A847);
const _kLineColor = Color(0xFFB8A96A);
const _kOffWhite   = Color(0xFFF2F0EF);

// ── Fixed logical page dimensions (A4 ratio) ──────────────────────────────────
const double _kPageW = 800.0;
const double _kPageH = 1131.0; // 800 * √2

// ── Stroke model ──────────────────────────────────────────────────────────────
class Stroke {
  final List<Offset> points;
  final Color color;
  final double width;
  final bool erase;

  Stroke({
    required this.points,
    required this.color,
    required this.width,
    this.erase = false,
  });

  Map<String, dynamic> toJson() => {
        'points': points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
        'color': color.value,
        'width': width,
        'erase': erase,
      };

  factory Stroke.fromJson(Map<String, dynamic> json) => Stroke(
        points: (json['points'] as List)
            .map((p) => Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()))
            .toList(),
        color: Color(json['color'] as int),
        width: (json['width'] as num).toDouble(),
        erase: json['erase'] ?? false,
      );
}

// ── Stroke painter ────────────────────────────────────────────────────────────
class StrokePainter extends CustomPainter {
  final List<Stroke> strokes;
  StrokePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    // saveLayer isolates the annotation layer so BlendMode.clear
    // erases only strokes within this layer, not the page background.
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
            prev.dx, prev.dy, (prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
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

// ── Editor screen ─────────────────────────────────────────────────────────────
class NotebookEditorScreen extends StatefulWidget {
  final NotebookModel notebook;
  const NotebookEditorScreen({super.key, required this.notebook});

  @override
  State<NotebookEditorScreen> createState() => _NotebookEditorScreenState();
}

class _NotebookEditorScreenState extends State<NotebookEditorScreen> {
  final _repository = NotebookRepository();
  final _repaintKey = GlobalKey();

  int _currentPage = 0;
  int _totalPages  = 1;
  bool _isSaving   = false;
  Timer? _autoSaveTimer;
  late NotebookModel _notebook;

  List<Stroke> _strokes = [];
  Stroke? _currentStroke;
  bool _isDirty = false;
  bool _showToolbar = true;

  Color      _color = Colors.black;
  Color      _highlightColor = const Color(0xFFFFEB3B);
  double     _width = 4.0;
  _DrawTool  _tool  = _DrawTool.view;
  bool       _showColorPicker = false;

  // ── Viewport transform ────────────────────────────────────────────────────
  double _scale = 1.0;
  Offset _pan   = Offset.zero;
  Size   _lastViewSize = Size.zero;

  // ── Pointer tracking (for draw vs pinch-zoom) ─────────────────────────────
  final Map<int, Offset> _pointers = {};

  // Pinch state captured at pinch start
  double _scaleAtPinch = 1.0;
  Offset _panAtPinch   = Offset.zero;
  Offset _pinchMid0    = Offset.zero;
  double _pinchDist0   = 1.0;

  // ── Init / lifecycle ──────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _notebook   = widget.notebook;
    _totalPages = widget.notebook.pageCount;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPage(0));
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    // Fire-and-forget — never call setState after dispose
    _repository.saveStrokes(
      widget.notebook.id,
      _currentPage,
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

  // Convert viewport coords → page coords
  Offset _toPage(Offset pt) => (pt - _pan) / _scale;

  bool _isStylus(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus ||
      e.kind == PointerDeviceKind.invertedStylus;

  // ── Pointer event handlers ────────────────────────────────────────────────
  void _onPointerDown(PointerDownEvent e, Size v) {
    _pointers[e.pointer] = e.localPosition;

    if (_pointers.length == 1) {
      if (_isStylus(e) && _tool != _DrawTool.view) {
        // Stylus + active tool → start a stroke.
        // Flipping the Apple Pencil forces erase regardless of selected tool.
        final forceErase = e.kind == PointerDeviceKind.invertedStylus;
        final p = _toPage(e.localPosition);
        if (p.dx >= 0 && p.dx <= _kPageW && p.dy >= 0 && p.dy <= _kPageH) {
          setState(() {
            _currentStroke = Stroke(
              points: [p],
              color: _tool == _DrawTool.highlight
                  ? _highlightColor.withValues(alpha: 0.4)
                  : _color,
              width: _tool == _DrawTool.highlight ? _width * 4 : _width,
              erase: forceErase || _tool == _DrawTool.erase,
            );
          });
        }
      }
      // Finger: pan is handled in _onPointerMove
    } else if (_pointers.length == 2) {
      // Second touch → cancel any stroke, start pinch
      setState(() => _currentStroke = null);
      final pts = _pointers.values.toList();
      _pinchMid0  = (pts[0] + pts[1]) / 2;
      _pinchDist0 = (pts[1] - pts[0]).distance.clamp(1.0, double.infinity);
      _scaleAtPinch = _scale;
      _panAtPinch   = _pan;
    }
  }

  void _onPointerMove(PointerMoveEvent e, Size v) {
    final prev = _pointers[e.pointer];
    _pointers[e.pointer] = e.localPosition;

    if (_pointers.length == 1) {
      if (_isStylus(e) && _currentStroke != null) {
        // Stylus drawing
        final p = _toPage(e.localPosition);
        setState(() => _currentStroke!.points.add(p));
      } else if (!_isStylus(e) && prev != null) {
        // Finger always pans, regardless of selected tool
        final delta = e.localPosition - prev;
        setState(() => _pan = _clampPan(_pan + delta, _scale, v));
      }
    } else if (_pointers.length >= 2) {
      final pts = _pointers.values.toList();
      final mid  = (pts[0] + pts[1]) / 2;
      final dist = (pts[1] - pts[0]).distance.clamp(1.0, double.infinity);

      final minS   = _fitScale(v) * 0.9;
      final newS   = (_scaleAtPinch * dist / _pinchDist0).clamp(minS, 8.0);
      final factor = newS / _scaleAtPinch;

      // Zoom around the pinch midpoint
      var newPan = _pinchMid0 - (_pinchMid0 - _panAtPinch) * factor + (mid - _pinchMid0);
      newPan = _clampPan(newPan, newS, v);

      setState(() {
        _scale = newS;
        _pan   = newPan;
      });
    }
  }

  void _onPointerUp(PointerUpEvent e, Size v) {
    _pointers.remove(e.pointer);

    if (_pointers.isEmpty) {
      if (_currentStroke != null && _currentStroke!.points.length > 1) {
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
      await _repository.saveStrokes(
          widget.notebook.id, _currentPage, _strokes.map((s) => s.toJson()).toList());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _loadPage(int index) async {
    final data = await _repository.loadStrokes(widget.notebook.id, index);
    if (mounted) {
      setState(() => _strokes = data.map((e) => Stroke.fromJson(e)).toList());
    }
  }

  Future<void> _toggleStar() async {
    final old = _notebook;
    setState(() => _notebook = _notebook.copyWith(isStarred: !_notebook.isStarred));
    await _repository.toggleStar(old);
    // print ('Toggled star: ${_notebook.isStarred}');
  }

  void _switchPage(int i) async {
    await _save();
    setState(() {
      _currentPage = i;
      _strokes.clear();
      _currentStroke = null;
    });
    await _loadPage(i);
  }

  void _addPage() async {
    await _save();
    setState(() {
      _totalPages++;
      _currentPage = _totalPages - 1;
      _strokes.clear();
      _currentStroke = null;
    });
    await _repository.updatePageCount(widget.notebook.id, _totalPages);
  }

  Future<void> _export() async {
    final boundary = _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final dir  = await getApplicationDocumentsDirectory();
    final exportDir = Directory('${dir.path}/exported_notebooks');
    await exportDir.create(recursive: true);
    final file = File('${exportDir.path}/${widget.notebook.title}_p${_currentPage + 1}.png');
    await file.writeAsBytes(bytes);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Exported to ${file.path}'),
        behavior: SnackBarBehavior.floating,
      ));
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

              // Compute fit values for this frame without waiting for postFrameCallback,
              // so the very first render is already at the correct zoom-out level.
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

              // Sync state after frame when viewport changes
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
                    final delta = e.scrollDelta.dy;
                    final factor = delta < 0 ? 1.08 : 0.92;
                    final minS = _fitScale(viewSize) * 0.9;
                    final newS = (_scale * factor).clamp(minS, 8.0);
                    var newPan = e.localPosition - (e.localPosition - _pan) * (newS / _scale);
                    newPan = _clampPan(newPan, newS, viewSize);
                    setState(() { _scale = newS; _pan = newPan; });
                  }
                },
                child: Stack(
                children: [
                  // Grey surround
                  Positioned.fill(child: Container(color:_kOffWhite)),

                  // ── Page (transformed) ───────────────────────────────────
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
                                Positioned.fill(child: Container(color: Colors.white)),
                                Positioned.fill(
                                  child: CustomPaint(painter: _RuledLinePainter()),
                                ),
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: StrokePainter([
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

                  // ── Floating toolbar (toggled via toolbox icon in app bar) ──
                  if (_showToolbar)
                    Positioned(
                      top: 12, left: 0, right: 0,
                      child: Center(child: _buildToolbar()),
                    ),
                  // ── Color picker popup ──
                  if (_showToolbar && _showColorPicker)
                    Positioned(
                      top: 68, left: 0, right: 0,
                      child: Center(child: _buildColorPicker()),
                    ),
                ],
              ));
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
              widget.notebook.title,
              style: GoogleFonts.dmSans(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w500,
              ),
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
                    _notebook.isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 30,
                    color: Colors.white,
                  ),
                  onPressed: _toggleStar,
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

  // ── Floating toolbar ──────────────────────────────────────────────────────
  Widget _buildToolbar() {
    final activeColor = _tool == _DrawTool.highlight ? _highlightColor : _color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: _kMaroonDark.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(40),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 3))],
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
          // Stroke width options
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
                  width: w == 2.0 ? 2 : w == 4.0 ? 4 : 7,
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
      const Color(0xFFFFEB3B), // yellow
      const Color(0xFF69F0AE), // green
      const Color(0xFF40C4FF), // blue
      const Color(0xFFFF80AB), // pink
      const Color(0xFFFFAB40), // orange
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
          TextButton.icon(
            onPressed: _addPage,
            icon: const Icon(Icons.add, size: 16, color: _kGold),
            label: const Text('Add Page', style: TextStyle(color: _kGold, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

// ── Ruled line painter ────────────────────────────────────────────────────────
class _RuledLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.30)
      ..strokeWidth = 0.8;

    for (double y = 60; y < size.height; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // // Left margin line
    // canvas.drawLine(
    //   const Offset(60, 0),
    //   Offset(60, size.height),
    //   paint..color = Colors.red.withValues(alpha: 0.2),
    // );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ── Toolbar button ────────────────────────────────────────────────────────────
class _ToolBtn extends StatelessWidget {
  final Widget icon; // ✅ change this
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
          color: active ? const Color(0xFFD4A847).withValues(alpha: 0.25) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: icon
      ),
    );
  }
}
