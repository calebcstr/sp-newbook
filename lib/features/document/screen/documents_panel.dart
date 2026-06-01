import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:newbook/core/constants/app_constants.dart';
import 'package:flutter/cupertino.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../../data/models/document_model.dart';
import '../bloc/document_bloc.dart';
import 'document_editor_screen.dart';


const _kMaroon = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kOlive = Color(0xFF6B7A2A);
const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);
const _kCreamy = Color(0xFFEADDBB);

class DocumentsPanel extends StatelessWidget {
  final String userId;
  const DocumentsPanel({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DocumentBloc()..add(DocumentLoadRequested(userId)),
      child: BlocBuilder<DocumentBloc, DocumentState>(
        builder: (context, state) {
          return switch (state) {
            DocumentLoading() => const Center(
                child: CircularProgressIndicator(color: _kGold)),
            DocumentFoldersLoaded(:final folders, :final folderCounts) =>
              _FolderGridView(
                  folders: folders,
                  folderCounts: folderCounts,
                  userId: userId),
            DocumentFolderContentsLoaded(
              :final folderName,
              :final documents
            ) =>
              _FolderContentsView(
                  folderName: folderName,
                  documents: documents,
                  userId: userId),
            DocumentError(:final message) => Center(
                child: Text(message,
                    style: GoogleFonts.hedvigLettersSerif(color: _kCream))),
            _ => const SizedBox(),
          };
        },
      ),
    );
  }
}

// ── Folder Grid View ──────────────────────────────────────────────────────────

class _FolderGridView extends StatelessWidget {
  final List<String> folders;
  final Map<String, int> folderCounts;
  final String userId;

  const _FolderGridView({
    required this.folders,
    required this.folderCounts,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            'Documents',
            style: GoogleFonts.hedvigLettersSerif( 
              color: _kCream,
              fontSize: 35,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Divider(color: _kGold.withOpacity(0.6), height: 1),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: folders.isEmpty
              ? _emptyState(context)
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: folders.length + 1,
                  itemBuilder: (context, index) {
                    if (index == folders.length) {
                      return _AddFolderCard(
                          onTap: () => _showCreateFolderDialog(context));
                    }
                    final folder = folders[index];
                    return _FolderCard(
                      name: folder,
                      count: folderCounts[folder] ?? 0,
                      userId: userId,
                      onTap: () => context
                          .read<DocumentBloc>()
                          .add(DocumentFolderOpened(folder)),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_outlined,
              size: 64, color: _kGold.withOpacity(0.4)),
          const SizedBox(height: 12),
          Text('No folders yet',
              style: GoogleFonts.dmSans(color: _kCreamy, fontSize: 18)),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: () => _showCreateFolderDialog(context),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                  color: _kGold,
                  borderRadius: BorderRadius.circular(8)),
              child: Text('Create Folder',
                  style: GoogleFonts.dmSans(
                      color: _kMaroon, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateFolderDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroonDark,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Create a new Folder',
            style: GoogleFonts.dmSans(
                color: _kCream, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: GoogleFonts.dmSans(color: _kCream),
          decoration: InputDecoration(
            hintText: 'e.g. CMSC 12',
            hintStyle:
                GoogleFonts.dmSans(color: _kCreamy.withOpacity(0.5)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  BorderSide(color: _kGold.withOpacity(0.5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _kGold),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: GoogleFonts.hedvigLettersSerif(color: _kCreamy)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _kOlive,
              foregroundColor: _kCream,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                context.read<DocumentBloc>().add(
                    DocumentFolderCreateRequested(
                        userId: userId, folderName: name));
                Navigator.pop(ctx);
              }
            },
            child: const Text('Create Folder'),
          ),
        ],
      ),
    );
  }
}

// ── Folder Contents View ──────────────────────────────────────────────────────

class _FolderContentsView extends StatelessWidget {
  final String folderName;
  final List<DocumentModel> documents;
  final String userId;

  const _FolderContentsView({
    required this.folderName,
    required this.documents,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header with back button
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 24, 24, 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded,
                    color: _kCream, size: 28),
                onPressed: () => context
                    .read<DocumentBloc>()
                    .add(DocumentFolderClosed()),
              ),
              //make it so that if the folder name is too long, it will be truncated with an ellipsis
              Expanded(
                child: Text(
                  folderName,
                  style: GoogleFonts.hedvigLettersSerif(
                      color: _kCream,
                      fontSize: 35,
                      fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Divider(color: _kGold.withOpacity(0.6), height: 1),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: documents.length + 1,
            itemBuilder: (context, index) {
              if (index == documents.length) {
                return _AddDocumentCard(
                    onTap: () =>
                        _pickAndUpload(context));
              }
              return _DocumentCard(
                  document: documents[index]);
            },
          ),
        ),
      ],
    );
  }

  Future<void> _pickAndUpload(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    final path = file.path;
    if (path == null) return;

    final title = file.name.replaceAll('.pdf', '');

    if (context.mounted) {
      context.read<DocumentBloc>().add(DocumentUploadRequested(
            userId: userId,
            title: title,
            localPath: path,
            folderName: folderName,
          ));
    }
  }
}

// ── Folder Card ───────────────────────────────────────────────────────────────

class _FolderCard extends StatelessWidget {
  final String name;
  final int count;
  final String userId;
  final VoidCallback onTap;

  const _FolderCard({
    required this.name,
    required this.count,
    required this.userId,
    required this.onTap,
  });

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
                  color: _kGold.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 8),
            _SheetOption(
              icon: Icons.delete_outline_rounded,
              label: 'Delete Folder',
              color: Colors.redAccent,
              onTap: () {
                Navigator.pop(ctx);
                _confirmDeleteFolder(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteFolder(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroonDark,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        title: Text('Delete Folder?',
            style: GoogleFonts.dmSans(
                color: _kCream, fontWeight: FontWeight.w700)),
        content: Text(
          'This will permanently delete "$name" and all its documents, '
          'annotations, and files. This cannot be undone.',
          style: GoogleFonts.dmSans(color: _kCreamy, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: GoogleFonts.hedvigLettersSerif(color: _kCreamy)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              context.read<DocumentBloc>().add(
                    DocumentFolderDeleteRequested(
                      userId: userId,
                      folderName: name,
                    ),
                  );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    return GestureDetector(
      onTap: onTap,
      onLongPress: () => _showOptions(context),
      child: Column(
        children: [
        Expanded(
          child: Center(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedFolder01,
              size: isLandscape ? 500 : 300, // adjust size depending on horizontal padding and grid spacing to fill card nicely
              color: _kCream.withOpacity(1.0), // or _kCream depending on your theme
              
            ),
          ),
        ),
          const SizedBox(height: 8),
          Text(
            name,
            style: GoogleFonts.dmSans(
                color: _kCream,
                fontSize: isLandscape ? 20 : 15,
                fontWeight: FontWeight.w500),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Document Card ─────────────────────────────────────────────────────────────

class _DocumentCard extends StatelessWidget {
  final DocumentModel document;

  const _DocumentCard({required this.document});

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                DocumentViewerScreen(document: document)),
      ),
      onLongPress: () => _showOptions(context),
      child: Column(
        children: [
        Expanded(
          child: Center(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedFile01,
              size: isLandscape ? 500 : 300, // adjust size as needed
              color: _kCream.withOpacity(1.0), // or _kCream depending on your theme
            ),
          ),
        ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  document.title,
                  style: GoogleFonts.dmSans(
                      color: _kCream,
                      fontSize: isLandscape ? 20 : 15,
                      fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                document.isStarred ? Icons.star_rounded : Icons.star_border_rounded,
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
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: _kGold.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2)),
            ),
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
                context
                    .read<DocumentBloc>()
                    .add(DocumentDuplicateRequested(document));
                Navigator.pop(ctx);
              },
            ),
            _SheetOption(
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
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        title: Text('Delete Document?',
            style: GoogleFonts.hedvigLettersSerif(
                color: _kCream, fontWeight: FontWeight.w700)),
        content: Text(
          'This will permanently delete "${document.title}", its annotations, '
          'and the local file. This cannot be undone.',
          style: GoogleFonts.hedvigLettersSerif(color: _kCreamy, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: GoogleFonts.hedvigLettersSerif(color: _kCreamy)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              context
                  .read<DocumentBloc>()
                  .add(DocumentDeleteRequested(document));
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showRenameDialog(BuildContext context) {
    final controller = TextEditingController(text: document.title);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kMaroonDark,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        title: Text('Rename Document',
            style: GoogleFonts.hedvigLettersSerif(
                color: _kCream, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: GoogleFonts.hedvigLettersSerif(color: _kCream),
          decoration: InputDecoration(
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: _kGold.withOpacity(0.5))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _kGold)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: GoogleFonts.hedvigLettersSerif(color: _kCreamy))),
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
                context.read<DocumentBloc>().add(
                    DocumentRenameRequested(
                        documentId: document.id,
                        newTitle: title));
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

// ── Add Cards ─────────────────────────────────────────────────────────────────

class _AddFolderCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AddFolderCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Center(
        child: Icon(Icons.add_circle_outline_rounded,
            color: _kGold.withOpacity(0.7), size: 50),
      ),
    );
  }
}

class _AddDocumentCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AddDocumentCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Center(
        child: Icon(Icons.add_circle_outline_rounded,
            color: _kGold.withOpacity(0.7), size: 48),
      ),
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
          style:
              GoogleFonts.dmSans(color: color, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}

// // ── Folder Painter ────────────────────────────────────────────────────────────

// class _FolderPainter extends CustomPainter {
//   @override
//   void paint(Canvas canvas, Size size) {
//     final paint = Paint()
//       ..color = _kMaroonDark
//       ..style = PaintingStyle.fill;

//     final borderPaint = Paint()
//       ..color = _kGold
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 1.8;

//     final path = Path();
//     final w = size.width;
//     final h = size.height;

//     // Folder tab
//     path.moveTo(w * 0.08, h * 0.22);
//     path.lineTo(w * 0.08, h * 0.18);
//     path.quadraticBezierTo(w * 0.08, h * 0.12, w * 0.14, h * 0.12);
//     path.lineTo(w * 0.38, h * 0.12);
//     path.quadraticBezierTo(w * 0.44, h * 0.12, w * 0.46, h * 0.18);
//     path.lineTo(w * 0.48, h * 0.22);

//     // Folder body
//     path.lineTo(w * 0.92, h * 0.22);
//     path.quadraticBezierTo(w * 0.98, h * 0.22, w * 0.98, h * 0.28);
//     path.lineTo(w * 0.98, h * 0.92);
//     path.quadraticBezierTo(w * 0.98, h * 0.98, w * 0.92, h * 0.98);
//     path.lineTo(w * 0.08, h * 0.98);
//     path.quadraticBezierTo(w * 0.02, h * 0.98, w * 0.02, h * 0.92);
//     path.lineTo(w * 0.02, h * 0.28);
//     path.quadraticBezierTo(w * 0.02, h * 0.22, w * 0.08, h * 0.22);
//     path.close();

//     canvas.drawPath(path, paint);
//     canvas.drawPath(path, borderPaint);
//   }

//   @override
//   bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
// }

// // ── Document File Painter ─────────────────────────────────────────────────────

// class _DocumentFilePainter extends CustomPainter {
//   @override
//   void paint(Canvas canvas, Size size) {
//     final paint = Paint()
//       ..color = _kMaroonDark
//       ..style = PaintingStyle.fill;

//     final borderPaint = Paint()
//       ..color = _kGold
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 1.8;

//     final w = size.width;
//     final h = size.height;
//     const foldSize = 0.22; // folded corner as fraction of width

//     final path = Path();
//     path.moveTo(w * 0.06, 0);
//     path.lineTo(w * (1 - foldSize), 0);
//     path.lineTo(w, h * foldSize);
//     path.lineTo(w, h);
//     path.lineTo(0, h);
//     path.lineTo(0, h * 0.08);
//     path.quadraticBezierTo(0, 0, w * 0.06, 0);
//     path.close();

//     canvas.drawPath(path, paint);
//     canvas.drawPath(path, borderPaint);

//     // Folded corner triangle
//     final foldPaint = Paint()
//       ..color = _kGold.withOpacity(0.3)
//       ..style = PaintingStyle.fill;
//     final foldBorder = Paint()
//       ..color = _kGold
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 1.8;

//     final fold = Path();
//     fold.moveTo(w * (1 - foldSize), 0);
//     fold.lineTo(w * (1 - foldSize), h * foldSize);
//     fold.lineTo(w, h * foldSize);
//     fold.close();

//     canvas.drawPath(fold, foldPaint);
//     canvas.drawPath(fold, foldBorder);
//   }

//   @override
//   bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
// }
