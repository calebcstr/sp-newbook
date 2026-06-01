import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';

import '../bloc/notebook_bloc.dart';
import '../../../data/models/notebook_model.dart';
import '../../../core/constants/app_constants.dart';
import 'notebook_editor_screen.dart';

const _kMaroon = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kOlive = Color(0xFF6B7A2A);
const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);
const _kCreamy = Color(0xFFEADDBB);

// ── Notebooks Panel ───────────────────────────────────────────────────────────

class NotebooksPanel extends StatelessWidget {
  final NotebookState state;
  final String userId;

  const NotebooksPanel({super.key, required this.state, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            'Notebooks',
            style: GoogleFonts.hedvigLettersSerif(
              color: _kCream,
              fontSize: 35,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Divider(color: _kGold.withValues(alpha: 0.6), height: 1),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: switch (state) {
            NotebookLoading() => const Center(
                child: CircularProgressIndicator(color: _kGold)),
            NotebookError(:final message) =>
              Center(child: Text(message, style: GoogleFonts.hedvigLettersSerif(color: _kCream))),
            NotebookLoaded(:final notebooks) => notebooks.isEmpty
                ? _emptyState()
                : _grid(context, notebooks),
            _ => const SizedBox(),
          },
        ),
      ],
    );
  }

  Widget _grid(BuildContext context, List<NotebookModel> notebooks) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: notebooks.length + 1,
      itemBuilder: (context, index) {
        if (index == notebooks.length) {
          return _AddCard(onTap: () => _showCreateDialog(context));
        }
        return NotebookCard(notebook: notebooks[index]);
      },
    );
  }

  Widget _emptyState() {
    return Builder(builder: (context) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.menu_book_rounded,
                size: 64, color: _kGold.withValues(alpha: 0.4)),
            const SizedBox(height: 12),
            Text('No notebooks yet',
                style: GoogleFonts.dmSans(color: _kCreamy, fontSize: 18)),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => _showCreateDialog(context),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: _kGold,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Create Notebook',
                    style: GoogleFonts.dmSans(
                        color: _kMaroon, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      );
    });
  }

  void _showCreateDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroon,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Create a new notebook',
            style: GoogleFonts.dmSans(color: _kCream, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: GoogleFonts.dmSans(color: _kCream),
          decoration: InputDecoration(
            hintText: 'Personal',
            hintStyle: GoogleFonts.dmSans(color: _kCreamy.withValues(alpha: 0.5)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: _kGold.withValues(alpha: 0.5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kGold),
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _kOlive,
              foregroundColor: _kCream,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final title = controller.text.trim();
              if (title.isNotEmpty) {
                context.read<NotebookBloc>().add(NotebookCreateRequested(
                      userId: userId,
                      title: title,
                      color: notebookColors.first,
                    ));
                Navigator.pop(ctx);
              }
            },
            child: const Text('Create Notebook'),
          ),
        ],
      ),
    );
  }
}

// ── Notebook Card ─────────────────────────────────────────────────────────────

class NotebookCard extends StatelessWidget {
  final NotebookModel notebook;
  const NotebookCard({super.key, required this.notebook});

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => NotebookEditorScreen(notebook: notebook)),
      ),
      onLongPress: () => _showOptions(context),
      child: Column(
        children: [
          Expanded(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedNotebook,
              size: isLandscape ? 500 : 300,
              color: _kCream.withValues(alpha: 1.0),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  notebook.title,
                  style: GoogleFonts.dmSans(
                    color: _kCream,
                    fontSize: isLandscape ? 20 : 15,
                    fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
               Icon(
                notebook.isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                color: _kOlive,
                size: isLandscape ? 20 : 15,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _kMaroonDark,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: _kGold.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 8),
            NotebookSheetOption(
              icon: Icons.drive_file_rename_outline,
              label: 'Rename',
              onTap: () {
                Navigator.pop(ctx);
                _showRenameDialog(context);
              },
            ),
            NotebookSheetOption(
              icon: Icons.copy_rounded,
              label: 'Duplicate',
              onTap: () {
                context.read<NotebookBloc>().add(NotebookDuplicateRequested(notebook));
                Navigator.pop(ctx);
              },
            ),
            NotebookSheetOption(
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              color: Colors.redAccent,
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroonDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Delete Notebook?',
            style: GoogleFonts.hedvigLettersSans(
                color: _kCream, fontWeight: FontWeight.w700)),
        content: Text(
          'This will permanently delete "${notebook.title}" and all its pages. '
          'This cannot be undone.',
          style: GoogleFonts.dmSans(color: _kCreamy, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: GoogleFonts.dmSans(color: _kCreamy)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              context
                  .read<NotebookBloc>()
                  .add(NotebookDeleteRequested(notebook.id));
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showRenameDialog(BuildContext context) {
    final controller = TextEditingController(text: notebook.title);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroon,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Rename Notebook',
            style: GoogleFonts.dmSans(color: _kCream, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: GoogleFonts.dmSans(color: _kCream),
          decoration: InputDecoration(
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: _kGold.withValues(alpha: 0.5))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _kGold)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: GoogleFonts.dmSans(color: _kCreamy))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: _kOlive,
                foregroundColor: _kCream,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            onPressed: () {
              final title = controller.text.trim();
              if (title.isNotEmpty) {
                context.read<NotebookBloc>().add(NotebookRenameRequested(
                    notebookId: notebook.id, newTitle: title));
                Navigator.pop(ctx);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ── Add Card ──────────────────────────────────────────────────────────────────

class _AddCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AddCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Icon(Icons.add_circle_outline_rounded,
                    color: _kGold.withValues(alpha: 0.7), size: 50),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sheet Option ──────────────────────────────────────────────────────────────

class NotebookSheetOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const NotebookSheetOption({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = _kCream,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label,
          style: GoogleFonts.dmSans(
              color: color, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}
