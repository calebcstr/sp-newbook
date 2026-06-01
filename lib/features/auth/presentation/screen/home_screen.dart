//import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
//import 'package:googleapis/firestore/v1.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../document/bloc/document_bloc.dart';
import '../../../auth/presentation/screen/login_screen.dart';
import '../../../notebook/bloc/notebook_bloc.dart';
import '../../../document/screen/documents_panel.dart';
import '../../../../data/repositories/notebook_repository.dart';
import '../../../classroom_sync/screen/classroom_sync_screen.dart';
import '../../../notebook/screen/notebooks_panel.dart';
import '../../../starred/screen/starred_panel.dart';

// ── Theme Colors ──────────────────────────────────────────────────────────────
const _kMaroon = Color(0xFF7B1A1A);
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
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => NotebookBloc()
            ..add(NotebookLoadRequested(widget.user.userId)),
        ),
        BlocProvider(
          create: (_) => DocumentBloc()
            ..add(DocumentLoadRequested(widget.user.userId)),
        ),
      ],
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
          resizeToAvoidBottomInset: false,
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
                        _Section.notebooks => NotebooksPanel(
                            state: state, userId: widget.user.userId),
                        _Section.documents =>
                          DocumentsPanel(userId: widget.user.userId),
                        _Section.starred => BlocBuilder<DocumentBloc, DocumentState>(
                            builder: (context, docState) => StarredPanel(
                              notebookState: state,
                              documentState: docState,
                            ),
                          ),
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
    // ignore: unused_local_variable
    final notebookRepository = NotebookRepository();

    return Container(
      width: 200,
      color: _kMaroon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: Text(
              'NewBook',
              style: GoogleFonts.hedvigLettersSerif(
                color: _kCream,
                fontWeight: FontWeight.w800,
                fontSize: 35,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Welcome back,\n${user.displayName.split(' ').first}',
              style: GoogleFonts.hedvigLettersSerif(color: _kCreamy, fontSize: 23),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Divider(color: _kGold.withValues(alpha: 0.5), height: 1),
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

          // Sync Google Classroom
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: GestureDetector(
              onTap: () {
                final googleSignIn = context.read<AuthBloc>().googleSignIn;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClassroomSyncScreen(
                      userId: user.userId,
                      googleSignIn: googleSignIn,
                    ),
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: _kMaroon.withValues(alpha: 0.4),
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                  border: Border.all(
                      color: _kGold.withValues(alpha: 0.35), width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.sync_rounded, color: _kGold, size: 30),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Sync Google Classroom',
                        style: GoogleFonts.hedvigLettersSerif(
                            color: _kCream,
                            fontSize: 18,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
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
                  const Icon(Icons.logout_rounded, color: _kGold, size: 30),
                  const SizedBox(width: 10),
                  Text('Sign out',
                      style: GoogleFonts.hedvigLettersSerif(
                          color: _kCream, fontSize: 18)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Nav Item ──────────────────────────────────────────────────────────────────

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
                style: GoogleFonts.hedvigLettersSerif(
                  color: isSelected ? _kCream : _kCreamy.withValues(alpha: 0.8),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 20,
                ),
              ),
            ),
            if (badge != null)
              Text(
                '$badge',
                style: GoogleFonts.hedvigLettersSerif(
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
