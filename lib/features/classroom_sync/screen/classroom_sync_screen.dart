import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../shared/services/google_classroom_service.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/screen/home_screen.dart';
import '../bloc/classroom_sync_bloc.dart';

// ── Theme ─────────────────────────────────────────────────────────────────────
const _kMaroon     = Color(0xFF7B1A1A);
const _kMaroonDark = Color(0xFF5C1212);
const _kOlive      = Color(0xFF6B7A2A);
const _kGold       = Color(0xFFD4A847);
const _kCream      = Color(0xFFF5EDD6);
const _kCreamy     = Color(0xFFEADDBB);

class ClassroomSyncScreen extends StatelessWidget {
  final String userId;
  final GoogleSignIn googleSignIn;

  /// When `true` the screen was launched right after first sign-in.
  /// On completion it navigates to HomeScreen instead of popping.
  final bool isInitialSync;

  const ClassroomSyncScreen({
    super.key,
    required this.userId,
    required this.googleSignIn,
    this.isInitialSync = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ClassroomSyncBloc(
        service: GoogleClassroomService(googleSignIn),
      )..add(ClassroomSyncLoadCourses(userId: userId)),
      child: _SyncView(userId: userId, isInitialSync: isInitialSync),
    );
  }
}

class _SyncView extends StatelessWidget {
  final String userId;
  final bool isInitialSync;
  const _SyncView({required this.userId, this.isInitialSync = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kMaroon,
      body: SafeArea(
        child: BlocBuilder<ClassroomSyncBloc, ClassroomSyncState>(
          builder: (context, state) => switch (state) {
            ClassroomSyncInitial()        => _loadingView('Connecting…'),
            ClassroomSyncLoadingCourses() => _loadingView('Loading classrooms…'),
            ClassroomSyncCoursesLoaded s  =>
              _CourseSelectionView(
                state: s,
                userId: userId,
                isInitialSync: isInitialSync,
              ),
            ClassroomSyncInProgress s     => _ProgressView(state: s),
            ClassroomSyncComplete s       =>
              _CompleteView(state: s, isInitialSync: isInitialSync, userId: userId),
            ClassroomSyncError s          =>
              _ErrorView(message: s.message, isInitialSync: isInitialSync, userId: userId),
            _ => const SizedBox(),
          },
        ),
      ),
    );
  }

  Widget _loadingView(String message) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: _kGold),
            const SizedBox(height: 20),
            Text(message,
                style: const TextStyle(color: _kCreamy, fontSize: 16)),
          ],
        ),
      );
}

// ── Course selection ──────────────────────────────────────────────────────────

class _CourseSelectionView extends StatelessWidget {
  final ClassroomSyncCoursesLoaded state;
  final String userId;
  final bool isInitialSync;

  const _CourseSelectionView({
    required this.state,
    required this.userId,
    this.isInitialSync = false,
  });

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ClassroomSyncBloc>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header ────────────────────────────────────────────────────────
        Container(
          color: _kMaroonDark,
          padding: EdgeInsets.fromLTRB(isInitialSync ? 20 : 8, 16, 16, 12),
          child: Row(
            children: [
              if (!isInitialSync)
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded,
                      color: Colors.white, size: 28),
                  onPressed: () => Navigator.pop(context),
                ),
              Expanded(
                child: Text(
                  isInitialSync
                      ? 'Welcome! Select your classrooms'
                      : 'Sync Google Classroom',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),

        // ── Subtitle ──────────────────────────────────────────────────────
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 4),
          child: Text(
            'Select classrooms to sync',
            style: TextStyle(
                color: _kCream, fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            'A notebook and document folder will be created for each '
            'selected classroom. PDF materials will be imported automatically.',
            style: TextStyle(
                color: _kCreamy.withValues(alpha: 0.8), fontSize: 13),
          ),
        ),

        // ── Select/Deselect all ───────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              TextButton(
                onPressed: () => bloc.add(ClassroomSyncSelectAll()),
                child: const Text('Select all',
                    style: TextStyle(color: _kGold, fontSize: 13)),
              ),
              const SizedBox(width: 4),
              TextButton(
                onPressed: () => bloc.add(ClassroomSyncDeselectAll()),
                child: Text('Deselect all',
                    style: TextStyle(
                        color: _kCreamy.withValues(alpha: 0.7),
                        fontSize: 13)),
              ),
              const Spacer(),
              Text(
                '${state.selectedIds.length} selected',
                style: TextStyle(
                    color: _kCreamy.withValues(alpha: 0.6), fontSize: 13),
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Divider(color: _kGold.withValues(alpha: 0.4), height: 1),
        ),

        // ── Course list ───────────────────────────────────────────────────
        Expanded(
          child: state.courses.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.school_outlined,
                          size: 56, color: _kGold.withValues(alpha: 0.4)),
                      const SizedBox(height: 12),
                      const Text('No active classrooms found.',
                          style:
                              TextStyle(color: _kCreamy, fontSize: 15)),
                      const SizedBox(height: 6),
                      Text(
                        'Make sure you are enrolled in active\ncourses on Google Classroom.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: _kCreamy.withValues(alpha: 0.6),
                            fontSize: 13),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding:
                      const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: state.courses.length,
                  itemBuilder: (_, i) {
                    final course = state.courses[i];
                    return _CourseRow(
                      course: course,
                      selected: state.selectedIds.contains(course.id),
                      onToggle: () =>
                          bloc.add(ClassroomSyncToggleCourse(course.id)),
                    );
                  },
                ),
        ),

        // ── Sync button ───────────────────────────────────────────────────
        _SyncButton(
          enabled: state.selectedIds.isNotEmpty,
          count: state.selectedIds.length,
          userId: userId,
        ),
        if (isInitialSync)
          Container(
            color: _kMaroonDark,
            padding: const EdgeInsets.only(bottom: 12),
            child: Center(
              child: TextButton(
                onPressed: () {
                  final authState = context.read<AuthBloc>().state;
                  if (authState is AuthAuthenticated) {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => HomeScreen(user: authState),
                      ),
                    );
                  }
                },
                child: Text(
                  'Skip for now',
                  style: TextStyle(
                    color: _kCreamy.withValues(alpha: 0.6),
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CourseRow extends StatelessWidget {
  final ClassroomCourse course;
  final bool selected;
  final VoidCallback onToggle;

  const _CourseRow({
    required this.course,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? _kOlive.withValues(alpha: 0.25)
              : _kMaroonDark.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? _kGold.withValues(alpha: 0.6)
                : Colors.white12,
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: selected ? _kGold : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: selected ? _kGold : Colors.white38,
                  width: 1.5,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 14, color: _kMaroon)
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.name,
                    style: const TextStyle(
                        color: _kCream,
                        fontSize: 14,
                        fontWeight: FontWeight.w600),
                  ),
                  if (course.section != null &&
                      course.section!.isNotEmpty)
                    Text(
                      course.section!,
                      style: TextStyle(
                          color: _kCreamy.withValues(alpha: 0.7),
                          fontSize: 12),
                    ),
                ],
              ),
            ),
            const Icon(Icons.school_outlined,
                color: _kGold, size: 18),
          ],
        ),
      ),
    );
  }
}

class _SyncButton extends StatelessWidget {
  final bool enabled;
  final int count;
  final String userId;

  const _SyncButton({
    required this.enabled,
    required this.count,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kMaroonDark,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: enabled ? _kGold : Colors.white12,
            foregroundColor:
                enabled ? _kMaroon : Colors.white38,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            elevation: enabled ? 2 : 0,
          ),
          onPressed: enabled
              ? () => context
                  .read<ClassroomSyncBloc>()
                  .add(ClassroomSyncStart(userId))
              : null,
          child: Text(
            enabled
                ? 'Sync $count Classroom${count == 1 ? '' : 's'}'
                : 'Select at least one classroom',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

// ── Progress ──────────────────────────────────────────────────────────────────

class _ProgressView extends StatelessWidget {
  final ClassroomSyncInProgress state;
  const _ProgressView({required this.state});

  @override
  Widget build(BuildContext context) {
    final progress = state.totalCourses > 0
        ? state.completedCourses / state.totalCourses
        : 0.0;

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Syncing…',
            style: TextStyle(
                color: _kCream,
                fontSize: 26,
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 32),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation(_kGold),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Course ${state.completedCourses + 1} of ${state.totalCourses}',
            style: TextStyle(
                color: _kCreamy.withValues(alpha: 0.7), fontSize: 13),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _kMaroonDark,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.school_rounded,
                        color: _kGold, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.currentCourseName,
                        style: const TextStyle(
                            color: _kCream,
                            fontSize: 15,
                            fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _kGold),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.activity,
                        style: TextStyle(
                            color: _kCreamy.withValues(alpha: 0.8),
                            fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Complete ──────────────────────────────────────────────────────────────────

class _CompleteView extends StatelessWidget {
  final ClassroomSyncComplete state;
  final bool isInitialSync;
  final String userId;
  const _CompleteView({
    required this.state,
    this.isInitialSync = false,
    this.userId = '',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                    color: _kOlive, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              const Text(
                'Sync complete!',
                style: TextStyle(
                    color: _kCream,
                    fontSize: 26,
                    fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 32),
          _StatRow(
              icon: Icons.school_rounded,
              label: 'Classrooms synced',
              value: '${state.syncedCourses}'),
          _StatRow(
              icon: Icons.menu_book_rounded,
              label: 'Notebooks created',
              value: '${state.createdNotebooks}'),
          _StatRow(
              icon: Icons.picture_as_pdf_rounded,
              label: 'PDFs imported',
              value: '${state.importedDocuments}'),
          if (state.failedDownloads > 0)
            _StatRow(
                icon: Icons.warning_amber_rounded,
                label: 'Files skipped',
                value: '${state.failedDownloads}',
                valueColor: Colors.orangeAccent),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _kGold,
                foregroundColor: _kMaroon,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                if (isInitialSync) {
                  // Navigate to home, replacing the entire stack
                  final authState = context.read<AuthBloc>().state;
                  if (authState is AuthAuthenticated) {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => HomeScreen(user: authState),
                      ),
                    );
                  }
                } else {
                  Navigator.pop(context);
                }
              },
              child: Text(
                  isInitialSync ? 'Get Started' : 'Done',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor = _kGold,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: _kGold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label,
                style:
                    const TextStyle(color: _kCreamy, fontSize: 15)),
          ),
          Text(
            value,
            style: TextStyle(
                color: valueColor,
                fontSize: 18,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ── Error ─────────────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final String message;
  final bool isInitialSync;
  final String userId;
  const _ErrorView({
    required this.message,
    this.isInitialSync = false,
    this.userId = '',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: Colors.redAccent, size: 56),
          const SizedBox(height: 16),
          const Text('Sync failed',
              style: TextStyle(
                  color: _kCream,
                  fontSize: 22,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: _kCreamy.withValues(alpha: 0.8), fontSize: 14),
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kCream,
                  side: const BorderSide(color: Colors.white24),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  if (isInitialSync) {
                    // Skip sync and go straight to home
                    final authState = context.read<AuthBloc>().state;
                    if (authState is AuthAuthenticated) {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => HomeScreen(user: authState),
                        ),
                      );
                    }
                  } else {
                    Navigator.pop(context);
                  }
                },
                child: Text(isInitialSync ? 'Skip' : 'Go back'),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kGold,
                  foregroundColor: _kMaroon,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => context
                    .read<ClassroomSyncBloc>()
                    .add(ClassroomSyncLoadCourses(userId: userId)),
                child: const Text('Try again',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
