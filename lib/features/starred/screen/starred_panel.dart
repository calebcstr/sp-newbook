import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../notebook/bloc/notebook_bloc.dart';
import '../../document/bloc/document_bloc.dart';
import '../../../data/models/notebook_model.dart';
import '../../../data/models/document_model.dart';
import '../../notebook/screen/notebooks_panel.dart';
import '../../document/screen/document_editor_screen.dart';

const _kGold = Color(0xFFD4A847);
const _kCream = Color(0xFFF5EDD6);
const _kCreamy = Color(0xFFEADDBB);

// ── Starred Panel ─────────────────────────────────────────────────────────────

class StarredPanel extends StatelessWidget {
  final NotebookState notebookState;
  final DocumentState documentState;

  const StarredPanel({
    super.key,
    required this.notebookState,
    required this.documentState,
  });

  @override
  Widget build(BuildContext context) {
    final starredNotebooks = notebookState is NotebookLoaded
        ? (notebookState as NotebookLoaded).notebooks.where((n) => n.isStarred).toList()
        : <NotebookModel>[];

    final List<DocumentModel> starredDocs;
    if (documentState is DocumentFoldersLoaded) {
      starredDocs = (documentState as DocumentFoldersLoaded)
          .allDocuments
          .where((d) => d.isStarred && d.title != '__folder_sentinel__')
          .toList();
    } else if (documentState is DocumentFolderContentsLoaded) {
      starredDocs = (documentState as DocumentFolderContentsLoaded)
          .allDocuments
          .where((d) => d.isStarred && d.title != '__folder_sentinel__')
          .toList();
    } else {
      starredDocs = [];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text('Starred',
              style: GoogleFonts.hedvigLettersSerif(
                  color: _kCream, fontSize: 35, fontWeight: FontWeight.w800)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Divider(color: _kGold.withValues(alpha: 0.6), height: 1),
        ),
        const SizedBox(height: 16),
        if (starredNotebooks.isEmpty && starredDocs.isEmpty)
          Expanded(
            child: Center(
              child: Text('No starred items yet.',
                  style: GoogleFonts.dmSans(color: _kCreamy, fontSize: 18),
                  
              )                  
            ),
          )
        else
          Expanded(            
            child: CustomScrollView(
              slivers: [
                if (starredNotebooks.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text('Notebooks',
                          style: GoogleFonts.hedvigLettersSerif(
                              color: _kGold, fontSize: 20, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => NotebookCard(notebook: starredNotebooks[i]),
                        childCount: starredNotebooks.length,
                      ),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.85,
                      ),
                    ),
                  ),
                ],
                if (starredDocs.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Divider(color: _kGold.withValues(alpha: 0.6), height: 1),
                          const SizedBox(height: 8),
                          Text('Documents',
                              style: GoogleFonts.hedvigLettersSerif(
                                  color: _kGold, fontSize: 20, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => _StarredDocCard(document: starredDocs[i]),
                        childCount: starredDocs.length,
                      ),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.85,
                      ),
                    ),
                  ),
                ],
                const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
              ],
            ),
          ),
      ],
    );
  }
}

// ── Starred document card ─────────────────────────────────────────────────────

class _StarredDocCard extends StatelessWidget {
  final DocumentModel document;
  const _StarredDocCard({required this.document});

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DocumentViewerScreen(document: document),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedFile01,
                size: isLandscape ? 500 : 300,
                color: _kCream.withValues(alpha: 1.0),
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
                      color: _kCream, fontSize: isLandscape ? 20 : 15, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                document.isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                color: const Color(0xFF6B7A2A),
                size: isLandscape ? 20 : 15,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
