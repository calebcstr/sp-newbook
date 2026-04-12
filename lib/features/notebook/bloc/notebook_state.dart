part of 'notebook_bloc.dart';

abstract class NotebookState {}

class NotebookInitial extends NotebookState {}

class NotebookLoading extends NotebookState {}

class NotebookLoaded extends NotebookState {
  final List<NotebookModel> notebooks;
  NotebookLoaded(this.notebooks);
}

class NotebookError extends NotebookState {
  final String message;
  NotebookError(this.message);
}
