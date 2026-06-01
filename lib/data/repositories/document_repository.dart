import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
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

  // ── Resolve a stored filename to the current full path ────────────────────
  /// [stored] is either a bare filename ("abc.pdf") or a legacy absolute path.
  /// Always returns the correct absolute path for the current app install.
  Future<String> resolveLocalPath(String stored) async {
    if (stored.isEmpty) return stored;
    final dir = await getApplicationDocumentsDirectory();
    // Legacy: absolute path stored — keep only the filename to re-anchor it.
    if (stored.startsWith('/')) {
      return '${dir.path}/${stored.split('/').last}';
    }
    // Relative path (e.g. "CourseName/filename.pdf" or just "filename.pdf")
    return '${dir.path}/$stored';
  }

  // ── Create ────────────────────────────────────────────────────────────────
  Future<DocumentModel> createDocument({
    required String userId,
    required String title,
    required String localPath,
    required String folderName,
    String? courseId,
    String? courseName,
    String? driveFileId,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();

    // If given an absolute path (e.g. from FilePicker temp dir), copy the
    // file into the app documents directory and store only the filename.
    String storedPath = localPath;
    if (localPath.isNotEmpty && localPath.startsWith('/')) {
      final docsDir = await getApplicationDocumentsDirectory();
      final filename = '$id.pdf';
      final dest = File('${docsDir.path}/$filename');
      if (!await dest.exists()) {
        await File(localPath).copy(dest.path);
      }
      storedPath = filename;
    }

    final doc = DocumentModel(
      id: id,
      userId: userId,
      title: title,
      localPath: storedPath,
      folderName: folderName,
      courseId: courseId,
      courseName: courseName,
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
    // Resolve to an absolute path so createDocument treats it as a new file
    // to copy (its copy-on-absolute-path logic gives it a fresh UUID filename).
    final absolutePath = source.localPath.isNotEmpty
        ? await resolveLocalPath(source.localPath)
        : '';
    return createDocument(
      userId: source.userId,
      title: '${source.title} (Copy)',
      localPath: absolutePath,
      folderName: source.folderName,
      courseId: source.courseId,
      courseName: source.courseName,
    );
  }

  // ── Delete ────────────────────────────────────────────────────────────────

  /// Deletes a document and all associated data:
  /// - Firestore annotations subcollection
  /// - The main Firestore document record
  /// - The local PDF file on disk
  Future<void> deleteDocument(DocumentModel document) async {
    // 1. Delete annotations subcollection
    final annotationDocs = await _col
        .doc(document.id)
        .collection('annotations')
        .get();
    final batch = _db.batch();
    for (final a in annotationDocs.docs) {
      batch.delete(a.reference);
    }
    batch.delete(_col.doc(document.id));
    await batch.commit();

    // 2. Delete local file from device storage
    if (document.localPath.isNotEmpty) {
      try {
        final fullPath = await resolveLocalPath(document.localPath);
        final file = File(fullPath);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  // ── Toggle star ───────────────────────────────────────────────────────────
  Future<void> toggleStar(DocumentModel doc) async {
    await _col.doc(doc.id).update({'isStarred': !doc.isStarred});
  }

  // ── Delete folder ─────────────────────────────────────────────────────────

  /// Deletes every document in [folderName] (including annotations and local
  /// files), then removes sentinel records so the folder itself disappears.
  Future<void> deleteFolder({
    required String userId,
    required String folderName,
  }) async {
    final snap = await _col
        .where('userId', isEqualTo: userId)
        .where('folderName', isEqualTo: folderName)
        .get();

    for (final docSnap in snap.docs) {
      final model = DocumentModel.fromFirestore(docSnap);
      await deleteDocument(model);
    }
  }

  // ── Dedup helpers for Classroom sync ─────────────────────────────────────

  /// Returns all documents for [userId] as a one-shot fetch (no stream).
  Future<List<DocumentModel>> getAllUserDocuments(String userId) async {
    final snap = await _col
        .where('userId', isEqualTo: userId)
        .get();
    return snap.docs.map((d) => DocumentModel.fromFirestore(d)).toList();
  }

  /// Returns true if a document backed by [driveFileId] already exists for [userId].
  Future<bool> existsByDriveFileId(String userId, String driveFileId) async {
    final snap = await _col
        .where('userId', isEqualTo: userId)
        .where('driveFileId', isEqualTo: driveFileId)
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  /// Returns the [DocumentModel] backed by [driveFileId] for [userId], or null.
  Future<DocumentModel?> getByDriveFileId(
      String userId, String driveFileId) async {
    final snap = await _col
        .where('userId', isEqualTo: userId)
        .where('driveFileId', isEqualTo: driveFileId)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return DocumentModel.fromFirestore(snap.docs.first);
  }

  /// Updates only the [localPath] field of an existing document record.
  Future<void> updateLocalPath(String docId, String localPath) async {
    await _col.doc(docId).update({
      'localPath': localPath,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // ── Annotation strokes (per document per page) ────────────────────────────
  Future<void> saveAnnotations(
      String documentId, int pageIndex, List<Map<String, dynamic>> strokes) async {
    await _col
        .doc(documentId)
        .collection('annotations')
        .doc('page_$pageIndex')
        .set({'strokes': strokes, 'updatedAt': Timestamp.now()},
            SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> loadAnnotations(
      String documentId, int pageIndex) async {
    final doc = await _col
        .doc(documentId)
        .collection('annotations')
        .doc('page_$pageIndex')
        .get();
    if (!doc.exists) return [];
    return List<Map<String, dynamic>>.from(doc.data()!['strokes'] ?? []);
  }
}
