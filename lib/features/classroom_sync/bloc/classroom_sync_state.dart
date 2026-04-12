part of 'classroom_sync_bloc.dart';

abstract class ClassroomSyncState {}

class ClassroomSyncInitial extends ClassroomSyncState {}

class ClassroomSyncLoadingCourses extends ClassroomSyncState {}

class ClassroomSyncCoursesLoaded extends ClassroomSyncState {
  final List<ClassroomCourse> courses;
  final Set<String> selectedIds;

  ClassroomSyncCoursesLoaded({
    required this.courses,
    required this.selectedIds,
  });

  ClassroomSyncCoursesLoaded copyWith({Set<String>? selectedIds}) =>
      ClassroomSyncCoursesLoaded(
        courses: courses,
        selectedIds: selectedIds ?? this.selectedIds,
      );
}

class ClassroomSyncInProgress extends ClassroomSyncState {
  final int completedCourses;
  final int totalCourses;
  final String currentCourseName;
  final String activity;

  ClassroomSyncInProgress({
    required this.completedCourses,
    required this.totalCourses,
    required this.currentCourseName,
    required this.activity,
  });
}

class ClassroomSyncComplete extends ClassroomSyncState {
  final int syncedCourses;
  final int createdNotebooks;
  final int importedDocuments;
  final int failedDownloads;

  ClassroomSyncComplete({
    required this.syncedCourses,
    required this.createdNotebooks,
    required this.importedDocuments,
    required this.failedDownloads,
  });
}

class ClassroomSyncError extends ClassroomSyncState {
  final String message;
  ClassroomSyncError(this.message);
}
