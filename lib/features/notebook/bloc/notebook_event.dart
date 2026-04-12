part of 'notebook_bloc.dart';

abstract class NotebookEvent {}

class NotebookLoadRequested extends NotebookEvent {
  final String userId;
  NotebookLoadRequested(this.userId);
}

class NotebookCreateRequested extends NotebookEvent {
  final String userId;
  final String title;
  final String color;
  NotebookCreateRequested({
    required this.userId,
    required this.title,
    required this.color,
  });
}

class NotebookRenameRequested extends NotebookEvent {
  final String notebookId;
  final String newTitle;
  NotebookRenameRequested({required this.notebookId, required this.newTitle});
}

class NotebookDeleteRequested extends NotebookEvent {
  final String notebookId;
  NotebookDeleteRequested(this.notebookId);
}

class NotebookDuplicateRequested extends NotebookEvent {
  final NotebookModel notebook;
  NotebookDuplicateRequested(this.notebook);
}
