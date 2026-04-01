import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_painter_v2/flutter_painter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../data/models/document_model.dart';
import '../../../../data/repositories/document_repository.dart';


const _kMaroon = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);

class DocumentViewerScreen extends StatefulWidget {
  final DocumentModel document;
  const DocumentViewerScreen({super.key, required this.document});

  @override
  State<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  final _repository = DocumentRepository();
  final _pdfKey = GlobalKey<SfPdfViewerState>();
  final _repaintKey = GlobalKey();
  late PainterController _painterController;

  bool _isStarred = false;
  bool _annotationMode = false;
  _Tool _activeTool = _Tool.pen;
  Color _strokeColor = Colors.red;
  double _strokeWidth = _StrokeSize.medium;

  @override
  void initState() {
    super.initState();
    _isStarred = widget.document.isStarred;
    _initPainter();
  }

  void _initPainter() {
    _painterController = PainterController(
      settings: PainterSettings(
        freeStyle: FreeStyleSettings(
          color: _strokeColor,
          strokeWidth: _strokeWidth,
          mode: FreeStyleMode.draw,
        ),
        text: const TextSettings(
          textStyle: TextStyle(fontSize: 18, color: Colors.red),
        ),
        scale: const ScaleSettings(enabled: false),
      ),
    );
  }

  void _setTool(_Tool tool) {
    setState(() => _activeTool = tool);
    switch (tool) {
      case _Tool.pen:
        _painterController.freeStyleMode = FreeStyleMode.draw;
        _painterController.freeStyleStrokeWidth = _strokeWidth;
        _painterController.freeStyleColor = _strokeColor;
      case _Tool.text:
        _painterController.freeStyleMode = FreeStyleMode.none;
        _painterController.addText();
      case _Tool.highlight:
        _painterController.freeStyleMode = FreeStyleMode.draw;
        _painterController.freeStyleStrokeWidth = 24;
        _painterController.freeStyleColor =
            Colors.yellow.withOpacity(0.35);
      case _Tool.eraser:
        _painterController.freeStyleMode = FreeStyleMode.erase;
    }
  }

  void _setStrokeWidth(double width) {
    setState(() => _strokeWidth = width);
    if (_activeTool == _Tool.pen) {
      _painterController.freeStyleStrokeWidth = width;
    }
  }

  void _pickColor() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroonDark,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        title: const Text('Stroke Color',
            style: TextStyle(
                color: _kCream, fontWeight: FontWeight.w600)),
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
                _painterController.freeStyleColor = color;
                Navigator.pop(ctx);
              },
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _strokeColor == color
                        ? _kGold
                        : Colors.white24,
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

  Future<void> _exportAnnotatedPdf() async {
    try {
      final boundary = _repaintKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      final dir = await getApplicationDocumentsDirectory();
      final file = File(
          '${dir.path}/${widget.document.title}_annotated.png');
      await file.writeAsBytes(bytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Exported to ${file.path}'),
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

  @override
  void dispose() {
    _painterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Column(
            children: [
              _buildAppBar(),
              Expanded(
                child: RepaintBoundary(
                  key: _repaintKey,
                  child: Stack(
                    children: [
                      // PDF viewer
                      SfPdfViewer.file(
                        File(widget.document.localPath),
                        key: _pdfKey,
                        enableDoubleTapZooming: !_annotationMode,
                        canShowScrollHead: true,
                        canShowScrollStatus: true,
                      ),
                      // Annotation layer on top
                      if (_annotationMode)
                        Positioned.fill(
                          child: FlutterPainter(
                              controller: _painterController),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Floating toolbar
          if (_annotationMode)
            Positioned(
              top: kToolbarHeight +
                  MediaQuery.of(context).padding.top +
                  8,
              left: 0,
              right: 0,
              child: Center(child: _buildFloatingToolbar()),
            ),
        ],
      ),
    );
  }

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
          // Back
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded,
                color: Colors.white, size: 28),
            onPressed: () => Navigator.pop(context),
          ),
          // Star
          IconButton(
            icon: Icon(
              _isStarred
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: _isStarred ? _kGold : Colors.white,
              size: 24,
            ),
            onPressed: () async {
              setState(() => _isStarred = !_isStarred);
              await _repository.toggleStar(widget.document);
            },
          ),
          // Download/Export
          IconButton(
            icon: const Icon(Icons.download_rounded,
                color: Colors.white, size: 24),
            onPressed: _exportAnnotatedPdf,
          ),
          const Spacer(),
          // Title
          Flexible(
            child: Text(
              widget.document.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          // Toggle annotation mode
          IconButton(
            icon: Icon(
              _annotationMode
                  ? Icons.edit_off_rounded
                  : Icons.edit_rounded,
              color:
                  _annotationMode ? _kGold : Colors.white,
              size: 22,
            ),
            onPressed: () =>
                setState(() => _annotationMode = !_annotationMode),
            tooltip: _annotationMode
                ? 'Exit annotation'
                : 'Annotate',
          ),
          // Undo
          if (_annotationMode)
            IconButton(
              icon: const Icon(Icons.undo_rounded,
                  color: Colors.white, size: 22),
              onPressed: () => _painterController.undo(),
            ),
        ],
      ),
    );
  }

  Widget _buildFloatingToolbar() {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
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
          // Text
          _ToolbarIcon(
            label: 'Tt',
            isActive: _activeTool == _Tool.text,
            onTap: () => _setTool(_Tool.text),
          ),
          const SizedBox(width: 16),
          // Pen
          _ToolbarIcon(
            icon: Icons.edit_rounded,
            isActive: _activeTool == _Tool.pen,
            onTap: () => _setTool(_Tool.pen),
          ),
          const SizedBox(width: 16),
          // Color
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
                border:
                    Border.all(color: Colors.white38, width: 1.5),
              ),
            ),
          ),
          const SizedBox(width: 16),
          // Stroke sizes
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
}

// ── Tool Enum ─────────────────────────────────────────────────────────────────

enum _Tool { text, pen, highlight, eraser }

class _StrokeSize {
  static const double thin = 2.0;
  static const double medium = 4.0;
  static const double thick = 8.0;
}

// ── Toolbar Icon ──────────────────────────────────────────────────────────────

class _ToolbarIcon extends StatelessWidget {
  final IconData? icon;
  final String? label;
  final bool isActive;
  final VoidCallback onTap;

  const _ToolbarIcon({
    this.icon,
    this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isActive
              ? _kGold.withOpacity(0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: label != null
            ? Text(label!,
                style: TextStyle(
                  color: isActive ? _kGold : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ))
            : Icon(icon,
                color: isActive ? _kGold : Colors.white,
                size: 20),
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
