import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import '../../../shared/services/google_classroom_service.dart';
import '../../../shared/services/sync_preferences_service.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/document_repository.dart';
import '../../../data/models/document_model.dart';
import '../../../core/constants/app_constants.dart';

part 'classroom_sync_event.dart';
part 'classroom_sync_state.dart';

class ClassroomSyncBloc extends Bloc<ClassroomSyncEvent, ClassroomSyncState> {
  final GoogleClassroomService _service;
  final NotebookRepository _notebookRepo;
  final DocumentRepository _documentRepo;
  final SyncPreferencesService _syncPrefs;

  ClassroomSyncBloc({
    required GoogleClassroomService service,
    NotebookRepository? notebookRepo,
    DocumentRepository? documentRepo,
    SyncPreferencesService? syncPrefs,
  })  : _service = service,
        _notebookRepo = notebookRepo ?? NotebookRepository(),
        _documentRepo = documentRepo ?? DocumentRepository(),
        _syncPrefs = syncPrefs ?? SyncPreferencesService(),
        super(ClassroomSyncInitial()) {
    on<ClassroomSyncLoadCourses>(_onLoadCourses);
    on<ClassroomSyncToggleCourse>(_onToggleCourse);
    on<ClassroomSyncSelectAll>(_onSelectAll);
    on<ClassroomSyncDeselectAll>(_onDeselectAll);
    on<ClassroomSyncStart>(_onStart);
  }

  // ── Load courses ──────────────────────────────────────────────────────────

  Future<void> _onLoadCourses(
      ClassroomSyncLoadCourses event, Emitter<ClassroomSyncState> emit) async {
    emit(ClassroomSyncLoadingCourses());
    try {
      final courses = await _service.getActiveCourses();

      // If we have a userId, try to load previously synced course IDs
      Set<String> selectedIds;
      if (event.userId != null) {
        final saved = await _syncPrefs.getSyncedCourseIds(event.userId!);
        if (saved.isNotEmpty) {
          // Only pre-select courses that still exist in the active list
          selectedIds = courses
              .where((c) => saved.contains(c.id))
              .map((c) => c.id)
              .toSet();
        } else {
          // First time — select all
          selectedIds = courses.map((c) => c.id).toSet();
        }
      } else {
        selectedIds = courses.map((c) => c.id).toSet();
      }

      emit(ClassroomSyncCoursesLoaded(
          courses: courses, selectedIds: selectedIds));
    } catch (e) {
      emit(ClassroomSyncError('Failed to load courses: $e'));
    }
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  void _onToggleCourse(
      ClassroomSyncToggleCourse event, Emitter<ClassroomSyncState> emit) {
    final s = state;
    if (s is! ClassroomSyncCoursesLoaded) return;
    final updated = Set<String>.from(s.selectedIds);
    if (updated.contains(event.courseId)) {
      updated.remove(event.courseId);
    } else {
      updated.add(event.courseId);
    }
    emit(s.copyWith(selectedIds: updated));
  }

  void _onSelectAll(
      ClassroomSyncSelectAll event, Emitter<ClassroomSyncState> emit) {
    final s = state;
    if (s is! ClassroomSyncCoursesLoaded) return;
    emit(s.copyWith(selectedIds: s.courses.map((c) => c.id).toSet()));
  }

  void _onDeselectAll(
      ClassroomSyncDeselectAll event, Emitter<ClassroomSyncState> emit) {
    final s = state;
    if (s is! ClassroomSyncCoursesLoaded) return;
    emit(s.copyWith(selectedIds: {}));
  }

  // ── Sync ──────────────────────────────────────────────────────────────────

  Future<void> _onStart(
      ClassroomSyncStart event, Emitter<ClassroomSyncState> emit) async {
    final s = state;
    if (s is! ClassroomSyncCoursesLoaded) return;

    final selected = s.courses
        .where((c) => s.selectedIds.contains(c.id))
        .toList();

    if (selected.isEmpty) return;

    // ── Ensure base export folders exist ─────────────────────────────────────
    final appDir = await getApplicationDocumentsDirectory();
    await Directory('${appDir.path}/exported_notebooks').create(recursive: true);
    await Directory('${appDir.path}/exported_pdfs').create(recursive: true);

    int createdNotebooks = 0;
    int importedDocuments = 0;
    int failedDownloads = 0;

    // Fetch all existing documents once — avoids one Firestore read per material
    final allDocs = await _documentRepo.getAllUserDocuments(event.userId);
    final byDriveId = <String, DocumentModel>{
      for (final d in allDocs)
        if (d.driveFileId != null) d.driveFileId!: d,
    };

    for (int i = 0; i < selected.length; i++) {
      final course = selected[i];

      // ── 1. Create notebook (skip if already exists for this courseId) ──────
      emit(ClassroomSyncInProgress(
        completedCourses: i,
        totalCourses: selected.length,
        currentCourseName: course.displayName,
        activity: 'Creating notebook…',
      ));

      final notebookExists =
          await _notebookRepo.existsByCourseId(event.userId, course.id);
      if (!notebookExists) {
        await _notebookRepo.createNotebook(
          userId: event.userId,
          title: course.name,
          color: notebookColors[i % notebookColors.length],
          courseId: course.id,
          courseName: course.displayName,
        );
        createdNotebooks++;
      }

      // ── 2. Fetch materials from Classroom API ─────────────────────────────
      emit(ClassroomSyncInProgress(
        completedCourses: i,
        totalCourses: selected.length,
        currentCourseName: course.displayName,
        activity: 'Fetching materials…',
      ));

      List<ClassroomMaterial> materials;
      try {
        materials = await _service.getCourseMaterials(course.id);
      } catch (_) {
        materials = [];
      }

      // ── 3. Download each PDF material ─────────────────────────────────────
      for (int j = 0; j < materials.length; j++) {
        final mat = materials[j];

        // Check if this material is already recorded — in-memory lookup, no DB read
        final existing = byDriveId[mat.driveFileId];

        if (existing != null) {
          // Record exists — but verify the local file is actually on this device.
          // It may be missing on a new device or after a reinstall.
          final fullPath =
              await _documentRepo.resolveLocalPath(existing.localPath);
          if (await File(fullPath).exists()) continue; // file present — skip

          // File missing locally — re-download and update the stored path
          emit(ClassroomSyncInProgress(
            completedCourses: i,
            totalCourses: selected.length,
            currentCourseName: course.displayName,
            activity:
                'Restoring "${mat.title}" (${j + 1}/${materials.length})…',
          ));

          final localPath = await _service.downloadAsPdf(mat, course.name);
          if (localPath != null) {
            await _documentRepo.updateLocalPath(existing.id, localPath);
            importedDocuments++;
          } else {
            failedDownloads++;
          }
          continue;
        }

        // No record at all — download and create
        emit(ClassroomSyncInProgress(
          completedCourses: i,
          totalCourses: selected.length,
          currentCourseName: course.displayName,
          activity:
              'Downloading "${mat.title}" (${j + 1}/${materials.length})…',
        ));

        final localPath = await _service.downloadAsPdf(mat, course.name);

        if (localPath != null) {
          await _documentRepo.createDocument(
            userId: event.userId,
            title: mat.title,
            localPath: localPath,
            folderName: course.name,
            courseId: course.id,
            courseName: course.displayName,
            driveFileId: mat.driveFileId,
          );
          importedDocuments++;
        } else {
          failedDownloads++;
        }
      }
    }

    // Persist selected course IDs and mark initial sync as done
    await _syncPrefs.saveSyncedCourseIds(event.userId, s.selectedIds);
    await _syncPrefs.markInitialSyncDone(event.userId);

    emit(ClassroomSyncComplete(
      syncedCourses: selected.length,
      createdNotebooks: createdNotebooks,
      importedDocuments: importedDocuments,
      failedDownloads: failedDownloads,
    ));
  }
}
