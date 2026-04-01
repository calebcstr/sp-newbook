import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_painter_v2/flutter_painter.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../../../../data/models/notebook_model.dart';
import '../../../../data/repositories/notebook_repository.dart';

// ── Theme ─────────────────────────────────────────────────────────────────────
const _kMaroon = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);
const _kLineColor = Color(0xFFB8A96A); // gold-olive ruled lines

class NotebookEditorScreen extends StatefulWidget {
  final NotebookModel notebook;
  const NotebookEditorScreen({super.key, required this.notebook});

  @override
  State<NotebookEditorScreen> createState() => _NotebookEditorScreenState();
}

class _NotebookEditorScreenState extends State<NotebookEditorScreen> {
  final _repository = NotebookRepository();
  late PainterController _controller;
  // Repaint key targets the page content so exports/PNG snapshots use
  // exactly the same coordinate space as what the user sees, regardless
  // of device orientation.
  final _repaintKey = GlobalKey();

  int _currentPage = 0;
  int _totalPages = 1;
  bool _isSaving = false;
  bool _isStarred = false;
  Timer? _autoSaveTimer;

  // Cache of the current page's serialized content. This is updated on
  // every stroke and written to Firestore only when there's internet.
  Map<String, dynamic>? _currentPageCache;

  // Decoded background image for the current page, if any.
  ui.Image? _backgroundImage;

  // Tool state
  _Tool _activeTool = _Tool.pen;
  Color _strokeColor = Colors.black;
  double _strokeWidth = _StrokeSize.medium;

  @override
  void initState() {
    super.initState();
    _totalPages = widget.notebook.pageCount;
    _isStarred = widget.notebook.courseId != null;
    _initController();
    // Load initial page content after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPage(_currentPage);
    });
  }

  void _initController() {
    _controller = PainterController(
      settings: PainterSettings(
        freeStyle: FreeStyleSettings(
          color: _strokeColor,
          strokeWidth: _strokeWidth,
          mode: FreeStyleMode.draw,
        ),
        text: const TextSettings(
          textStyle: TextStyle(fontSize: 18, color: Colors.black),
        ),
  // We handle zooming at the page level with InteractiveViewer, so
  // internal painter scaling is disabled.
  scale: const ScaleSettings(enabled: false, minScale: 1, maxScale: 1),
      ),
    );
    _controller.addListener(_onCanvasChanged);
  }

  void _onCanvasChanged() {
    // Update in-memory cache for every stroke.
    _updateCurrentPageCache();

    // Debounce remote save to avoid hammering Firestore.
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), _saveCurrentPageDebounced);
  }

  /// Build a serializable representation of the current page.
  ///
  /// Currently this captures the page as a PNG image (base64 encoded) along
  /// with a timestamp. This keeps implementation simple while still allowing
  /// you to render previous notes as an image when reloading a page.
  Future<Map<String, dynamic>> _buildPageCache() async {
    final boundary =
        _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      debugPrint('[_buildPageCache] boundary is null');
      return {};
    }

    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      debugPrint('[_buildPageCache] byteData is null');
      return {};
    }

    final bytes = byteData.buffer.asUint8List();
    final base64Image = base64Encode(bytes);

    debugPrint('[_buildPageCache] built cache for page $_currentPage');

    return {
      'type': 'png',
      'data': base64Image,
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }

  Future<void> _updateCurrentPageCache() async {
    final cache = await _buildPageCache();
    if (cache.isEmpty) {
      debugPrint('[_updateCurrentPageCache] cache is empty, skipping');
      return;
    }

    if (!mounted) return;
    setState(() {
      _currentPageCache = cache;
    });
    debugPrint('[_updateCurrentPageCache] cache updated for page $_currentPage');
  }

  Future<void> _saveCurrentPageDebounced() async {
    if (_isSaving) {
      debugPrint('[_saveCurrentPageDebounced] already saving, skip');
      return;
    }
    if (_currentPageCache == null || _currentPageCache!.isEmpty) {
      debugPrint('[_saveCurrentPageDebounced] no cache to save');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      debugPrint('[_saveCurrentPageDebounced] saving strokes to Firestore...');
      await _repository.saveStrokes(
        widget.notebook.id,
        _currentPage,
        [_currentPageCache!],
      );
      debugPrint('[_saveCurrentPageDebounced] save complete');
    } catch (e) {
      debugPrint('[_saveCurrentPageDebounced] error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _exportPageAsPng() async {
    try {
      final boundary = _repaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();
      final dir = await getApplicationDocumentsDirectory();
      final file = File(
          '${dir.path}/${widget.notebook.title}_page${_currentPage + 1}.png');
      await file.writeAsBytes(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Saved to ${file.path}'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  void _switchPage(int index) async {
    _autoSaveTimer?.cancel();
    await _saveCurrentPageDebounced();
    setState(() => _currentPage = index);
    _currentPageCache = null;
    _controller.removeListener(_onCanvasChanged);
    _controller.dispose();
    _initController();
    await _loadPage(index);
  }

  void _addPage() async {
    _autoSaveTimer?.cancel();
    await _saveCurrentPageDebounced();
    setState(() {
      _totalPages++;
      _currentPage = _totalPages - 1;
      _currentPageCache = null;
    });
    // Persist the new page count to Firestore so list/grid shows correct value.
    await _repository.updatePageCount(widget.notebook.id, _totalPages);
    _controller.removeListener(_onCanvasChanged);
    _controller.dispose();
    _initController();
    await _loadPage(_currentPage);
  }

  Future<void> _loadPage(int pageIndex) async {
    final strokes = await _repository.loadStrokes(widget.notebook.id, pageIndex);
    if (strokes.isEmpty) {
      debugPrint('[_loadPage] no strokes for page $pageIndex');
      if (!mounted) return;
      setState(() => _backgroundImage = null);
      return;
    }

    final snapshot = strokes.first;
    debugPrint('[_loadPage] loaded strokes for page $pageIndex: ${snapshot.keys}');

    if (snapshot['type'] == 'png' && snapshot['data'] is String) {
      try {
        final bytes = base64Decode(snapshot['data'] as String);
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        if (!mounted) return;
        setState(() {
          _backgroundImage = frame.image;
        });
        debugPrint('[_loadPage] background image set for page $pageIndex');
      } catch (e) {
        debugPrint('[_loadPage] error decoding PNG: $e');
      }
    } else {
      if (!mounted) return;
      setState(() => _backgroundImage = null);
    }
  }

  void _setTool(_Tool tool) {
    setState(() => _activeTool = tool);
    switch (tool) {
      case _Tool.pen:
        _controller.freeStyleMode = FreeStyleMode.draw;
        _controller.freeStyleStrokeWidth = _strokeWidth;
        _controller.freeStyleColor = _strokeColor;
      case _Tool.text:
        _controller.freeStyleMode = FreeStyleMode.none;
        _controller.addText();
      case _Tool.highlight:
        _controller.freeStyleMode = FreeStyleMode.draw;
        _controller.freeStyleStrokeWidth = 24;
        _controller.freeStyleColor = Colors.yellow.withOpacity(0.35);
      case _Tool.eraser:
        _controller.freeStyleMode = FreeStyleMode.erase;
    }
  }

  void _setStrokeWidth(double width) {
    setState(() => _strokeWidth = width);
    if (_activeTool == _Tool.pen) {
      _controller.freeStyleStrokeWidth = width;
    }
  }

  void _pickColor() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroonDark,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Stroke Color',
            style: TextStyle(color: _kCream, fontWeight: FontWeight.w600)),
        content: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            Colors.black,
            Colors.white,
            Colors.blue,
            Colors.red,
            Colors.green,
            Colors.orange,
            Colors.purple,
            Colors.brown,
          ].map((color) {
            return GestureDetector(
              onTap: () {
                setState(() => _strokeColor = color);
                _controller.freeStyleColor = color;
                Navigator.pop(ctx);
              },
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _strokeColor == color ? _kGold : Colors.white24,
                    width: 2.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _controller.removeListener(_onCanvasChanged);
  // Best-effort save of any pending changes.
  _saveCurrentPageDebounced();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
  // Outer background (excess space around the page)
  backgroundColor: const Color(0xFFEEEEEE),
      body: Stack(
        children: [
          // ── Canvas with ruled lines ──────────────────────────────────────
          Column(
            children: [
              // Maroon app bar
              _buildAppBar(),
              // Canvas (page stays fixed ratio; outer grey is excess space)
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                      // Keep a fixed "page" aspect ratio so rotating between
                      // portrait and landscape does not stretch the notebook,
                      // it just reveals more margin around it.
                      const pageAspectRatio = 3 / 4; // width / height

                      final maxHeight = constraints.maxHeight;

                      // Fix the page height to the available height so that
                      // portrait and landscape use the same logical page
                      // dimensions; width may overflow horizontally and is
                      // handled via panning in InteractiveViewer.
                      double pageHeight = maxHeight;
                      double pageWidth = pageHeight * pageAspectRatio;

                      return Center(
                        child: InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 5.0,
                          boundaryMargin: const EdgeInsets.all(200),
                          panEnabled: true,
                          child: RepaintBoundary(
                            key: _repaintKey,
                            child: SizedBox(
                              width: pageWidth,
                              height: pageHeight,
                              child: Stack(
                                children: [
                                  // Page background
                                  Positioned.fill(
                                    child: Container(color: Colors.white),
                                  ),
                                  // Ruled lines background
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _RuledLinePainter(),
                                    ),
                                  ),
                                  // Previously saved page image (if any)
                                  if (_backgroundImage != null)
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: _ImagePainter(_backgroundImage!),
                                      ),
                                    ),
                                  // Painter canvas (no internal scaling; follows parent zoom)
                                  FlutterPainter(controller: _controller),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ),
              // Page navigation bar
              _buildPageBar(),
            ],
          ),

          // ── Floating toolbar ─────────────────────────────────────────────
          Positioned(
            top: kToolbarHeight + MediaQuery.of(context).padding.top + 8,
            left: 0,
            right: 0,
            child: Center(child: _buildFloatingToolbar()),
          ),
        ],
      ),
    );
  }

  // ── App Bar ───────────────────────────────────────────────────────────────

  Widget _buildAppBar() {
    return Container(
      color: _kMaroon,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top,
        left: 8,
        right: 16,
        bottom: 8,
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded,
                color: Colors.white, size: 28),
            onPressed: () async {
              _autoSaveTimer?.cancel();
              await _saveCurrentPageDebounced();
              if (mounted) Navigator.pop(context);
            },
          ),
          const Spacer(),
          // Save indicator
          if (_isSaving)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white54),
            ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(
              _isStarred ? Icons.star_rounded : Icons.star_border_rounded,
              color: _isStarred ? _kGold : Colors.white,
              size: 26,
            ),
            onPressed: () => setState(() => _isStarred = !_isStarred),
          ),
          const SizedBox(width: 4),
          Text(
            widget.notebook.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          // Export button
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            color: _kMaroonDark,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            onSelected: (val) {
              if (val == 'export') _exportPageAsPng();
              if (val == 'undo') _controller.undo();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'undo',
                child: Row(children: [
                  Icon(Icons.undo_rounded, color: _kCream, size: 18),
                  SizedBox(width: 8),
                  Text('Undo', style: TextStyle(color: _kCream)),
                ]),
              ),
              const PopupMenuItem(
                value: 'export',
                child: Row(children: [
                  Icon(Icons.ios_share_rounded, color: _kCream, size: 18),
                  SizedBox(width: 8),
                  Text('Export PNG', style: TextStyle(color: _kCream)),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Floating Toolbar ──────────────────────────────────────────────────────

  Widget _buildFloatingToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: _kMaroonDark,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Text tool
          _ToolbarIcon(
            icon: Icons.text_fields_rounded,
            label: 'Tt',
            isText: true,
            isActive: _activeTool == _Tool.text,
            onTap: () => _setTool(_Tool.text),
          ),
          const SizedBox(width: 16),

          // Pen tool
          _ToolbarIcon(
            icon: Icons.edit_rounded,
            isActive: _activeTool == _Tool.pen,
            onTap: () => _setTool(_Tool.pen),
          ),
          const SizedBox(width: 16),

          // Eraser tool
          _ToolbarIcon(
            icon: Icons.phonelink_erase_rounded,
            isActive: _activeTool == _Tool.eraser,
            onTap: () => _setTool(_Tool.eraser),
          ),
          const SizedBox(width: 16),

          // Color picker circle
          GestureDetector(
            onTap: _pickColor,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _activeTool == _Tool.highlight
                    ? Colors.yellow.withOpacity(0.7)
                    : _strokeColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white38, width: 1.5),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Stroke widths
          _StrokeOption(
            width: _StrokeSize.thin,
            isActive: _strokeWidth == _StrokeSize.thin,
            onTap: () => _setStrokeWidth(_StrokeSize.thin),
          ),
          const SizedBox(width: 10),
          _StrokeOption(
            width: _StrokeSize.medium,
            isActive: _strokeWidth == _StrokeSize.medium,
            onTap: () => _setStrokeWidth(_StrokeSize.medium),
          ),
          const SizedBox(width: 10),
          _StrokeOption(
            width: _StrokeSize.thick,
            isActive: _strokeWidth == _StrokeSize.thick,
            onTap: () => _setStrokeWidth(_StrokeSize.thick),
          ),
        ],
      ),
    );
  }

  // ── Page Bar ──────────────────────────────────────────────────────────────

  Widget _buildPageBar() {
    return Container(
      color: _kMaroon,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_totalPages, (i) {
                  final isActive = i == _currentPage;
                  return GestureDetector(
                    onTap: () => _switchPage(i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isActive ? _kGold : Colors.white12,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: isActive ? _kMaroon : Colors.white,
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
            label: const Text('Add Page',
                style: TextStyle(color: _kGold, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

// ── Ruled Line Painter ────────────────────────────────────────────────────────

class _RuledLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _kLineColor.withOpacity(0.5)
      ..strokeWidth = 0.8;

    const lineSpacing = 36.0;
    const startY = 60.0; // leave space for toolbar

    for (double y = startY; y < size.height; y += lineSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ImagePainter extends CustomPainter {
  final ui.Image image;

  _ImagePainter(this.image);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(image, src, dst, paint);
  }

  @override
  bool shouldRepaint(covariant _ImagePainter oldDelegate) => oldDelegate.image != image;
}

// ── Tool Enum ─────────────────────────────────────────────────────────────────

enum _Tool { text, pen, highlight, eraser }

// ── Stroke Sizes ──────────────────────────────────────────────────────────────

class _StrokeSize {
  static const double thin = 2.0;
  static const double medium = 4.0;
  static const double thick = 8.0;
}

// ── Toolbar Icon ──────────────────────────────────────────────────────────────

class _ToolbarIcon extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final bool isText;
  final String? label;

  const _ToolbarIcon({
    required this.icon,
    required this.isActive,
    required this.onTap,
    this.isText = false,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isActive ? _kGold.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: isText
            ? Text(
                label ?? 'Tt',
                style: TextStyle(
                  color: isActive ? _kGold : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              )
            : Icon(icon,
                color: isActive ? _kGold : Colors.white, size: 20),
      ),
    );
  }
}

// ── Stroke Option ─────────────────────────────────────────────────────────────

class _StrokeOption extends StatelessWidget {
  final double width;
  final bool isActive;
  final VoidCallback onTap;

  const _StrokeOption({
    required this.width,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 32,
        height: 20,
        child: Center(
          child: Container(
            height: width == _StrokeSize.thin
                ? 1.5
                : width == _StrokeSize.medium
                    ? 3
                    : 5,
            decoration: BoxDecoration(
              color: isActive ? _kGold : Colors.white60,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
    );
  }
}
