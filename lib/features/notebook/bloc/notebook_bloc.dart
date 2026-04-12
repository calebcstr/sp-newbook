import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/notebook_model.dart';
import '../../../../data/repositories/notebook_repository.dart';

part 'notebook_event.dart';
part 'notebook_state.dart';

class NotebookBloc extends Bloc<NotebookEvent, NotebookState> {
  final NotebookRepository _repository;
  StreamSubscription? _notebooksSubscription;

  NotebookBloc({NotebookRepository? repository})
      : _repository = repository ?? NotebookRepository(),
        super(NotebookInitial()) {
    on<NotebookLoadRequested>(_onLoadRequested);
    on<NotebookCreateRequested>(_onCreateRequested);
    on<NotebookRenameRequested>(_onRenameRequested);
    on<NotebookDeleteRequested>(_onDeleteRequested);
    on<NotebookDuplicateRequested>(_onDuplicateRequested);
  }

  Future<void> _onLoadRequested(
      NotebookLoadRequested event, Emitter<NotebookState> emit) async {
    emit(NotebookLoading());
    await emit.forEach(
      _repository.watchUserNotebooks(event.userId),
      onData: (notebooks) => NotebookLoaded(notebooks),
      onError: (e, _) => NotebookError(e.toString()),
    );
  }

  Future<void> _onCreateRequested(
      NotebookCreateRequested event, Emitter<NotebookState> emit) async {
    try {
      await _repository.createNotebook(
        userId: event.userId,
        title: event.title,
        color: event.color,
      );
    } catch (e) {
      emit(NotebookError(e.toString()));
    }
  }

  Future<void> _onRenameRequested(
      NotebookRenameRequested event, Emitter<NotebookState> emit) async {
    try {
      await _repository.renameNotebook(event.notebookId, event.newTitle);
    } catch (e) {
      emit(NotebookError(e.toString()));
    }
  }

  Future<void> _onDeleteRequested(
      NotebookDeleteRequested event, Emitter<NotebookState> emit) async {
    try {
      await _repository.deleteNotebook(event.notebookId);
    } catch (e) {
      emit(NotebookError(e.toString()));
    }
  }

  Future<void> _onDuplicateRequested(
      NotebookDuplicateRequested event, Emitter<NotebookState> emit) async {
    try {
      await _repository.duplicateNotebook(event.notebook);
    } catch (e) {
      emit(NotebookError(e.toString()));
    }
  }

  @override
  Future<void> close() {
    _notebooksSubscription?.cancel();
    return super.close();
  }
}
