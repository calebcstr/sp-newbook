import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/document_model.dart';
import '../../../../data/repositories/document_repository.dart';

part 'document_event.dart';
part 'document_state.dart';

class DocumentBloc extends Bloc<DocumentEvent, DocumentState> {
  final DocumentRepository _repository;
  String? _currentUserId;
  String? _openFolder;
  StreamSubscription? _sub;

  DocumentBloc({DocumentRepository? repository})
      : _repository = repository ?? DocumentRepository(),
        super(DocumentInitial()) {
    on<DocumentLoadRequested>(_onLoadRequested);
    on<DocumentFolderOpened>(_onFolderOpened);
    on<DocumentFolderClosed>(_onFolderClosed);
    on<DocumentFolderCreateRequested>(_onFolderCreateRequested);
    on<DocumentUploadRequested>(_onUploadRequested);
    on<DocumentRenameRequested>(_onRenameRequested);
    on<DocumentDuplicateRequested>(_onDuplicateRequested);
    on<DocumentDeleteRequested>(_onDeleteRequested);
    on<DocumentFolderDeleteRequested>(_onFolderDeleteRequested);
    on<DocumentStarToggled>(_onStarToggled);
  }

  Future<void> _onLoadRequested(
      DocumentLoadRequested event, Emitter<DocumentState> emit) async {
    _currentUserId = event.userId;
    emit(DocumentLoading());
    await emit.forEach(
      _repository.watchUserDocuments(event.userId),
      onData: (docs) {
        final realDocs =
            docs.where((d) => d.title != '__folder_sentinel__').toList();
        final allDocs = docs;
        final folders = allDocs.map((d) => d.folderName).toSet().toList()
          ..sort();
        final counts = {
          for (final f in folders)
            f: realDocs.where((d) => d.folderName == f).length
        };
        if (_openFolder != null) {
          final folderDocs =
              realDocs.where((d) => d.folderName == _openFolder).toList();
          return DocumentFolderContentsLoaded(
              folderName: _openFolder!,
              documents: folderDocs,
              allDocuments: realDocs);
        }
        return DocumentFoldersLoaded(
            folders: folders, folderCounts: counts, allDocuments: realDocs);
      },
      onError: (e, _) => DocumentError(e.toString()),
    );
  }

  Future<void> _onFolderOpened(
      DocumentFolderOpened event, Emitter<DocumentState> emit) async {
    _openFolder = event.folderName;
    if (_currentUserId != null) {
      add(DocumentLoadRequested(_currentUserId!));
    }
  }

  Future<void> _onFolderClosed(
      DocumentFolderClosed event, Emitter<DocumentState> emit) async {
    _openFolder = null;
    if (_currentUserId != null) {
      add(DocumentLoadRequested(_currentUserId!));
    }
  }

  Future<void> _onFolderCreateRequested(
      DocumentFolderCreateRequested event,
      Emitter<DocumentState> emit) async {
    await _repository.createFolder(
        userId: event.userId, folderName: event.folderName);
  }

  Future<void> _onUploadRequested(
      DocumentUploadRequested event, Emitter<DocumentState> emit) async {
    await _repository.createDocument(
      userId: event.userId,
      title: event.title,
      localPath: event.localPath,
      folderName: event.folderName,
    );
  }

  Future<void> _onRenameRequested(
      DocumentRenameRequested event, Emitter<DocumentState> emit) async {
    await _repository.renameDocument(event.documentId, event.newTitle);
  }

  Future<void> _onDuplicateRequested(
      DocumentDuplicateRequested event, Emitter<DocumentState> emit) async {
    await _repository.duplicateDocument(event.document);
  }

  Future<void> _onDeleteRequested(
      DocumentDeleteRequested event, Emitter<DocumentState> emit) async {
    await _repository.deleteDocument(event.document);
  }

  Future<void> _onFolderDeleteRequested(
      DocumentFolderDeleteRequested event, Emitter<DocumentState> emit) async {
    await _repository.deleteFolder(
      userId: event.userId,
      folderName: event.folderName,
    );
    _openFolder = null;
  }

  Future<void> _onStarToggled(
      DocumentStarToggled event, Emitter<DocumentState> emit) async {
    await _repository.toggleStar(event.document);
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
