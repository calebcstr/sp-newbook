part of 'classroom_sync_bloc.dart';

abstract class ClassroomSyncEvent {}

/// Fetch the list of active courses from Google Classroom.
/// When [userId] is provided, previously synced courses are pre-selected.
class ClassroomSyncLoadCourses extends ClassroomSyncEvent {
  final String? userId;
  ClassroomSyncLoadCourses({this.userId});
}

/// Toggle selection state for a single course.
class ClassroomSyncToggleCourse extends ClassroomSyncEvent {
  final String courseId;
  ClassroomSyncToggleCourse(this.courseId);
}

/// Select every loaded course.
class ClassroomSyncSelectAll extends ClassroomSyncEvent {}

/// Deselect every loaded course.
class ClassroomSyncDeselectAll extends ClassroomSyncEvent {}

/// Begin syncing the selected courses for [userId].
class ClassroomSyncStart extends ClassroomSyncEvent {
  final String userId;
  ClassroomSyncStart(this.userId);
}
