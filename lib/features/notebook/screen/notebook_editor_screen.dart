// FULL NOTEBOOK EDITOR (Stroke-based + Restored UI)

import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../../../../data/models/notebook_model.dart';
import '../../../../data/repositories/notebook_repository.dart';

// ── Theme ─────────────────────────────────────────────────────────────────────
const _kMaroon = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);
const _kLineColor = Color(0xFFB8A96A);

// ── Stroke Model ──────────────────────────────────────────────────────────────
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

  factory Stroke.fromJson(Map<String, dynamic> json) {
    return Stroke(
      points: (json['points'] as List)
          .map((p) => Offset(
                (p['x'] as num).toDouble(),
                (p['y'] as num).toDouble(),
              ))
          .toList(),
      color: Color(json['color']),
      width: (json['width'] as num).toDouble(),
      erase: json['erase'] ?? false,
    );
  }
}

// ── Painter ──────────────────────────────────────────────────────────────────
class StrokePainter extends CustomPainter {
  final List<Stroke> strokes;

  StrokePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..blendMode = s.erase ? BlendMode.clear : BlendMode.srcOver;

      final path = Path();

      if (s.points.isNotEmpty) {
        path.moveTo(s.points.first.dx, s.points.first.dy);
        for (int i = 1; i < s.points.length; i++) {
          path.lineTo(s.points[i].dx, s.points[i].dy);
        }
      }

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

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
  int _totalPages = 1;
  bool _isSaving = false;
  bool _isStarred = false;
  Timer? _autoSaveTimer;

  List<Stroke> _strokes = [];
  Stroke? _currentStroke;

  Color _color = Colors.black;
  double _width = 4.0;
  bool _erase = false;

  @override
  void initState() {
    super.initState();
    _totalPages = widget.notebook.pageCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPage(_currentPage);
    });
  }

  void _start(Offset p) {
    _currentStroke = Stroke(
      points: [p],
      color: _color,
      width: _width,
      erase: _erase,
    );
  }

  void _update(Offset p) {
    setState(() {
      _currentStroke?.points.add(p);
    });
  }

  void _end() {
    if (_currentStroke != null) {
      _strokes.add(_currentStroke!);
    }
    _currentStroke = null;
    _scheduleSave();
  }

  void _scheduleSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), _save);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      await _repository.saveStrokes(
        widget.notebook.id,
        _currentPage,
        _strokes.map((s) => s.toJson()).toList(),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _loadPage(int index) async {
    final data =
        await _repository.loadStrokes(widget.notebook.id, index);

    setState(() {
      _strokes = data.map<Stroke>((e) => Stroke.fromJson(e)).toList();
    });
  }

  void _switchPage(int i) async {
    await _save();
    setState(() => _currentPage = i);
    await _loadPage(i);
  }

  void _addPage() async {
    await _save();
    setState(() {
      _totalPages++;
      _currentPage = _totalPages - 1;
      _strokes.clear();
    });
    await _repository.updatePageCount(widget.notebook.id, _totalPages);
  }

  Future<void> _export() async {
    final boundary = _repaintKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return;

    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${widget.notebook.title}.png');
    await file.writeAsBytes(bytes);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEEEEEE),
      body: Stack(
        children: [
          Column(
            children: [
              _buildAppBar(),
              Expanded(
                child: GestureDetector(
                  onPanStart: (d) => _start(d.localPosition),
                  onPanUpdate: (d) => _update(d.localPosition),
                  onPanEnd: (_) => _end(),
                  child: RepaintBoundary(
                    key: _repaintKey,
                    child: Stack(
                      children: [
                        Positioned.fill(child: Container(color: Colors.white)),
                        Positioned.fill(
                          child: CustomPaint(painter: _RuledLinePainter()),
                        ),
                        CustomPaint(
                          painter: StrokePainter([
                            ..._strokes,
                            if (_currentStroke != null) _currentStroke!,
                          ]),
                          size: Size.infinite,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _buildPageBar(),
            ],
          ),
          Positioned(
            top: kToolbarHeight + MediaQuery.of(context).padding.top + 8,
            left: 0,
            right: 0,
            child: Center(child: _buildToolbar()),
          )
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
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded,
                color: Colors.white),
            onPressed: () async {
              await _save();
              Navigator.pop(context);
            },
          ),
          const Spacer(),
          if (_isSaving)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          IconButton(
            icon: const Icon(Icons.undo, color: Colors.white),
            onPressed: () {
              if (_strokes.isNotEmpty) {
                setState(() => _strokes.removeLast());
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.save, color: Colors.white),
            onPressed: _export,
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _kMaroonDark,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.brush, color: Colors.white),
            onPressed: () => setState(() => _erase = false),
          ),
          IconButton(
            icon: const Icon(Icons.auto_fix_off, color: Colors.white),
            onPressed: () => setState(() => _erase = true),
          ),
          GestureDetector(
            onTap: () => setState(() => _color = Colors.black),
            child: const CircleAvatar(backgroundColor: Colors.black),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => setState(() => _color = Colors.red),
            child: const CircleAvatar(backgroundColor: Colors.red),
          ),
        ],
      ),
    );
  }

  Widget _buildPageBar() {
    return Container(
      color: _kMaroon,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_totalPages, (i) {
                  return GestureDetector(
                    onTap: () => _switchPage(i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 34,
                      height: 34,
                      color: i == _currentPage ? _kGold : Colors.white12,
                      child: Center(child: Text('${i + 1}')),
                    ),
                  );
                }),
              ),
            ),
          ),
          IconButton(onPressed: _addPage, icon: Icon(Icons.add)),
        ],
      ),
    );
  }
}

class _RuledLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _kLineColor.withOpacity(0.5)
      ..strokeWidth = 0.8;

    for (double y = 60; y < size.height; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
