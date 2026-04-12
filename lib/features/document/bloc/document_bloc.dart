import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/document_model.dart';
import '../../../../data/repositories/document_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class DocumentEvent {}

class DocumentLoadRequested extends DocumentEvent {
  final String userId;
  DocumentLoadRequested(this.userId);
}

class DocumentFolderOpened extends DocumentEvent {
  final String folderName;
  DocumentFolderOpened(this.folderName);
}

class DocumentFolderClosed extends DocumentEvent {}

class DocumentFolderCreateRequested extends DocumentEvent {
  final String userId;
  final String folderName;
  DocumentFolderCreateRequested(
      {required this.userId, required this.folderName});
}

class DocumentUploadRequested extends DocumentEvent {
  final String userId;
  final String title;
  final String localPath;
  final String folderName;
  DocumentUploadRequested({
    required this.userId,
    required this.title,
    required this.localPath,
    required this.folderName,
  });
}

class DocumentRenameRequested extends DocumentEvent {
  final String documentId;
  final String newTitle;
  DocumentRenameRequested(
      {required this.documentId, required this.newTitle});
}

class DocumentDuplicateRequested extends DocumentEvent {
  final DocumentModel document;
  DocumentDuplicateRequested(this.document);
}

class DocumentDeleteRequested extends DocumentEvent {
  final DocumentModel document;
  DocumentDeleteRequested(this.document);
}

class DocumentFolderDeleteRequested extends DocumentEvent {
  final String userId;
  final String folderName;
  DocumentFolderDeleteRequested({
    required this.userId,
    required this.folderName,
  });
}

class DocumentStarToggled extends DocumentEvent {
  final DocumentModel document;
  DocumentStarToggled(this.document);
}

// ── States ────────────────────────────────────────────────────────────────────

abstract class DocumentState {}

class DocumentInitial extends DocumentState {}

class DocumentLoading extends DocumentState {}

class DocumentFoldersLoaded extends DocumentState {
  final List<String> folders;
  final Map<String, int> folderCounts;
  DocumentFoldersLoaded(
      {required this.folders, required this.folderCounts});
}

class DocumentFolderContentsLoaded extends DocumentState {
  final String folderName;
  final List<DocumentModel> documents;
  DocumentFolderContentsLoaded(
      {required this.folderName, required this.documents});
}

class DocumentError extends DocumentState {
  final String message;
  DocumentError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────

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
              folderName: _openFolder!, documents: folderDocs);
        }
        return DocumentFoldersLoaded(
            folders: folders, folderCounts: counts);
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
    // Return to folder list after deletion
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
