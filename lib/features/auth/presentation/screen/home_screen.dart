import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/screen/login_screen.dart';
import '../../../notebook/bloc/notebook_bloc.dart';
import '../../../../data/models/notebook_model.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../notebook/screen/notebook_editor_screen.dart';
import '../../../document/screen/documents_panel.dart';
import '../../../../data/repositories/notebook_repository.dart';


// ── Theme Colors ──────────────────────────────────────────────────────────────
const _kMaroon = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kOlive = Color(0xFF6B7A2A);
const _kOliveDark = Color(0xFF556120);
const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);
const _kCreamy = Color(0xFFEADDBB);

enum _Section { notebooks, documents, starred }

class HomeScreen extends StatefulWidget {
  final AuthAuthenticated user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _Section _section = _Section.notebooks;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotebookBloc()
        ..add(NotebookLoadRequested(widget.user.userId)),
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthUnauthenticated) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            );
          }
        },
        child: Scaffold(
          backgroundColor: _kMaroon,
          body: SafeArea(
            child: Row(
              children: [
                _Sidebar(
                  user: widget.user,
                  currentSection: _section,
                  onSectionChanged: (s) => setState(() => _section = s),
                ),
                const VerticalDivider(width: 1, color: _kGold),
                Expanded(
                  child: BlocBuilder<NotebookBloc, NotebookState>(
                    builder: (context, state) {
                      return switch (_section) {
                        _Section.notebooks => _NotebooksPanel(
                            state: state, userId: widget.user.userId),
                        _Section.documents => DocumentsPanel(userId: widget.user.userId),
                        _Section.starred =>
                          _StarredPanel(state: state),
                      };
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Sidebar ───────────────────────────────────────────────────────────────────

class _Sidebar extends StatelessWidget {
  final AuthAuthenticated user;
  final _Section currentSection;
  final ValueChanged<_Section> onSectionChanged;

  const _Sidebar({
    required this.user,
    required this.currentSection,
    required this.onSectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final notebookRepository = NotebookRepository();

    return Container(
      width: 200,
      color: _kOlive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: Text(
              'UPLB NewBook',
              style: const TextStyle(
                color: _kCream,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Welcome back,\n${user.displayName.split(' ').first}',
              style: const TextStyle(color: _kCreamy, fontSize: 13),
            ),
          ),

          // Icons row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.settings_rounded,
                      color: _kGold, size: 22),
                  onPressed: () {},
                ),
                const SizedBox(width: 12),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.account_circle_rounded,
                      color: _kGold, size: 22),
                  onPressed: () {},
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Divider(color: _kGold.withOpacity(0.5), height: 1),
          ),

          // Nav items
          _NavItem(
            label: 'Notebooks',
            isSelected: currentSection == _Section.notebooks,
            onTap: () => onSectionChanged(_Section.notebooks),
            badge: null,
          ),
          _NavItem(
            label: 'Documents',
            isSelected: currentSection == _Section.documents,
            onTap: () => onSectionChanged(_Section.documents),
            badge: null,
          ),
          _NavItem(
            label: 'Starred',
            isSelected: currentSection == _Section.starred,
            onTap: () => onSectionChanged(_Section.starred),
            badge: null,
          ),
          const Spacer(),

          // Danger area: delete all notebooks
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.redAccent,
              ),
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text(
                'Clear all data',
                style: TextStyle(fontSize: 12),
              ),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: _kMaroonDark,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    title: const Text(
                      'Delete all notebooks?',
                      style: TextStyle(
                          color: _kCream, fontWeight: FontWeight.w700),
                    ),
                    content: const Text(
                      'This will permanently delete all your notebooks and their pages. '
                      'This action cannot be undone.',
                      style: TextStyle(color: _kCreamy, fontSize: 13),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel',
                            style: TextStyle(color: _kCreamy)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: _kCream,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete all'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await notebookRepository.deleteAllUserNotebooks(user.userId);
                  // Refresh notebooks list in UI
                  context
                      .read<NotebookBloc>()
                      .add(NotebookLoadRequested(user.userId));
                }
              },
            ),
          ),

          // Sign out
          Padding(
            padding: const EdgeInsets.all(16),
            child: GestureDetector(
              onTap: () =>
                  context.read<AuthBloc>().add(AuthSignOutRequested()),
              child: Row(
                children: [
                  const Icon(Icons.logout_rounded, color: _kGold, size: 20),
                  const SizedBox(width: 8),
                  const Text('Sign out',
                      style: TextStyle(color: _kCream, fontSize: 13)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final int? badge;

  const _NavItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _kOliveDark : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected ? _kCream : _kCreamy.withOpacity(0.8),
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 14,
                ),
              ),
            ),
            if (badge != null)
              Text(
                '$badge',
                style: TextStyle(
                  color: _kGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Notebooks Panel ───────────────────────────────────────────────────────────

class _NotebooksPanel extends StatelessWidget {
  final NotebookState state;
  final String userId;

  const _NotebooksPanel({required this.state, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            'Notebooks',
            style: TextStyle(
              color: _kCream,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Divider(color: _kGold.withOpacity(0.6), height: 1),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: switch (state) {
            NotebookLoading() => const Center(
                child: CircularProgressIndicator(color: _kGold)),
            NotebookError(:final message) =>
              Center(child: Text(message, style: const TextStyle(color: _kCream))),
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
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.85,
      ),
      itemCount: notebooks.length + 1, // +1 for add button
      itemBuilder: (context, index) {
        if (index == notebooks.length) {
          return _AddCard(
            onTap: () => _showCreateDialog(context),
          );
        }
        return _NotebookCard(notebook: notebooks[index]);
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
                size: 64, color: _kGold.withOpacity(0.4)),
            const SizedBox(height: 12),
            const Text('No notebooks yet',
                style: TextStyle(color: _kCreamy, fontSize: 16)),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => _showCreateDialog(context),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: _kGold,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Create Notebook',
                    style: TextStyle(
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
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Create a new notebook',
            style: TextStyle(color: _kCream, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: _kCream),
          decoration: InputDecoration(
            hintText: 'Personal',
            hintStyle: TextStyle(color: _kCreamy.withOpacity(0.5)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: _kGold.withOpacity(0.5)),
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
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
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

class _NotebookCard extends StatelessWidget {
  final NotebookModel notebook;
  const _NotebookCard({required this.notebook});

  @override
  Widget build(BuildContext context) {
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
            child: CustomPaint(
              painter: _NotebookPainter(),
              child: Container(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  notebook.title,
                  style: const TextStyle(
                    color: _kCream,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              if (notebook.courseId != null) ...[
                const SizedBox(width: 4),
                const Icon(Icons.star_rounded, color: _kOlive, size: 14),
              ],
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
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: _kGold.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 8),
            _SheetOption(
              icon: Icons.drive_file_rename_outline,
              label: 'Rename',
              onTap: () {
                Navigator.pop(ctx);
                _showRenameDialog(context);
              },
            ),
            _SheetOption(
              icon: Icons.copy_rounded,
              label: 'Duplicate',
              onTap: () {
                context.read<NotebookBloc>().add(NotebookDuplicateRequested(notebook));
                Navigator.pop(ctx);
              },
            ),
            _SheetOption(
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              color: Colors.redAccent,
              onTap: () {
                context.read<NotebookBloc>().add(NotebookDeleteRequested(notebook.id));
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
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
        title: const Text('Rename Notebook',
            style: TextStyle(color: _kCream, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: _kCream),
          decoration: InputDecoration(
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: _kGold.withOpacity(0.5))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _kGold)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: _kCreamy))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: _kOlive, foregroundColor: _kCream,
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

// ── Notebook Painter (draws notebook shape) ───────────────────────────────────

class _NotebookPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _kMaroonDark
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = _kGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final spinePaint = Paint()
      ..color = _kGold.withOpacity(0.6)
      ..style = PaintingStyle.fill;

    // Spine
    final spineRect =
        RRect.fromRectAndCorners(
          Rect.fromLTWH(0, size.height * 0.08, size.width * 0.12, size.height * 0.84),
          topLeft: const Radius.circular(4),
          bottomLeft: const Radius.circular(4),
        );
    canvas.drawRRect(spineRect, spinePaint);

    // Cover
    final coverRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(size.width * 0.08, 0, size.width * 0.92, size.height),
      topRight: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
      topLeft: const Radius.circular(2),
      bottomLeft: const Radius.circular(2),
    );
    canvas.drawRRect(coverRect, paint);
    canvas.drawRRect(coverRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
                border: Border.all(
                    color: _kGold.withOpacity(0.4),
                    width: 1.5,
                    strokeAlign: BorderSide.strokeAlignInside),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Icon(Icons.add_circle_outline_rounded,
                    color: _kGold.withOpacity(0.7), size: 36),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Starred Panel ─────────────────────────────────────────────────────────────

class _StarredPanel extends StatelessWidget {
  final NotebookState state;
  const _StarredPanel({required this.state});

  @override
  Widget build(BuildContext context) {
    final starred = state is NotebookLoaded
        ? (state as NotebookLoaded)
            .notebooks
            .where((n) => n.courseId != null)
            .toList()
        : <NotebookModel>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text('Starred',
              style: TextStyle(
                  color: _kCream, fontSize: 28, fontWeight: FontWeight.w800)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Divider(color: _kGold.withOpacity(0.6), height: 1),
        ),
        const SizedBox(height: 16),
        if (starred.isEmpty)
          const Expanded(
            child: Center(
              child: Text('No starred items yet.',
                  style: TextStyle(color: _kCreamy)),
            ),
          )
        else
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.85,
              ),
              itemCount: starred.length,
              itemBuilder: (_, i) => _NotebookCard(notebook: starred[i]),
            ),
          ),
      ],
    );
  }
}

// ── Sheet Option ──────────────────────────────────────────────────────────────

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _SheetOption({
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
          style: TextStyle(color: color, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}