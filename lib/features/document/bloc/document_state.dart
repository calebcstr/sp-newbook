part of 'document_bloc.dart';

abstract class DocumentState {}

class DocumentInitial extends DocumentState {}

class DocumentLoading extends DocumentState {}

class DocumentFoldersLoaded extends DocumentState {
  final List<String> folders;
  final Map<String, int> folderCounts;
  final List<DocumentModel> allDocuments;
  DocumentFoldersLoaded(
      {required this.folders,
      required this.folderCounts,
      required this.allDocuments});
}

class DocumentFolderContentsLoaded extends DocumentState {
  final String folderName;
  final List<DocumentModel> documents;
  final List<DocumentModel> allDocuments;
  DocumentFolderContentsLoaded(
      {required this.folderName,
      required this.documents,
      required this.allDocuments});
}

class DocumentError extends DocumentState {
  final String message;
  DocumentError(this.message);
}
