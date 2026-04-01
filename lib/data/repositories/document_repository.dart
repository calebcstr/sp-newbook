import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/document_model.dart';

class DocumentRepository {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();

  DocumentRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  CollectionReference get _col => _db.collection('documents');

  // ── Watch all documents for a user ────────────────────────────────────────
  Stream<List<DocumentModel>> watchUserDocuments(String userId) {
    return _col
        .where('userId', isEqualTo: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => DocumentModel.fromFirestore(d)).toList());
  }

  // ── Get unique folder names ────────────────────────────────────────────────
  Stream<List<String>> watchFolders(String userId) {
    return watchUserDocuments(userId).map((docs) {
      final folders = docs.map((d) => d.folderName).toSet().toList();
      folders.sort();
      return folders;
    });
  }

  // ── Get documents inside a folder ─────────────────────────────────────────
  Stream<List<DocumentModel>> watchFolderDocuments(
      String userId, String folderName) {
    return watchUserDocuments(userId).map((docs) =>
        docs.where((d) => d.folderName == folderName).toList());
  }

  // ── Create ────────────────────────────────────────────────────────────────
  Future<DocumentModel> createDocument({
    required String userId,
    required String title,
    required String localPath,
    required String folderName,
    String? courseId,
    String? driveFileId,
  }) async {
    final now = DateTime.now();
    final doc = DocumentModel(
      id: _uuid.v4(),
      userId: userId,
      title: title,
      localPath: localPath,
      folderName: folderName,
      courseId: courseId,
      driveFileId: driveFileId,
      createdAt: now,
      updatedAt: now,
    );
    await _col.doc(doc.id).set(doc.toFirestore());
    return doc;
  }

  // ── Create folder (just needs a placeholder doc or pure name tracking) ────
  Future<void> createFolder({
    required String userId,
    required String folderName,
  }) async {
    // Folders are implicit — they exist as long as a document references them.
    // We store a sentinel record to persist empty folders.
    final now = DateTime.now();
    final sentinel = DocumentModel(
      id: _uuid.v4(),
      userId: userId,
      title: '__folder_sentinel__',
      localPath: '',
      folderName: folderName,
      createdAt: now,
      updatedAt: now,
    );
    await _col.doc(sentinel.id).set(sentinel.toFirestore());
  }

  // ── Rename ────────────────────────────────────────────────────────────────
  Future<void> renameDocument(String id, String newTitle) async {
    await _col.doc(id).update({
      'title': newTitle,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // ── Duplicate ─────────────────────────────────────────────────────────────
  Future<DocumentModel> duplicateDocument(DocumentModel source) async {
    return createDocument(
      userId: source.userId,
      title: '${source.title} (Copy)',
      localPath: source.localPath,
      folderName: source.folderName,
      courseId: source.courseId,
    );
  }

  // ── Delete ────────────────────────────────────────────────────────────────
  Future<void> deleteDocument(String id) async {
    await _col.doc(id).delete();
  }

  // ── Toggle star ───────────────────────────────────────────────────────────
  Future<void> toggleStar(DocumentModel doc) async {
    await _col.doc(doc.id).update({'isStarred': !doc.isStarred});
  }
}
