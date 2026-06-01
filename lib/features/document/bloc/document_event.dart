part of 'document_bloc.dart';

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
