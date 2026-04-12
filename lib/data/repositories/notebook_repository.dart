import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/notebook_model.dart';
import '../../core/constants/app_constants.dart';

class NotebookRepository {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();

  NotebookRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  CollectionReference get _col => _db.collection(notebooksCollection);

  // ── CRUD ──────────────────────────────────────────────────────────────────

  Stream<List<NotebookModel>> watchUserNotebooks(String userId) {
    return _col
        .where('userId', isEqualTo: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => NotebookModel.fromFirestore(d))
            .toList());
  }

  Future<NotebookModel> createNotebook({
    required String userId,
    required String title,
    String color = '#4A90D9',
    String? courseId,
    String? courseName,
  }) async {
    final now = DateTime.now();
    final notebook = NotebookModel(
      id: _uuid.v4(),
      userId: userId,
      title: title,
      color: color,
      courseId: courseId,
      courseName: courseName,
      createdAt: now,
      updatedAt: now,
    );
    await _col.doc(notebook.id).set(notebook.toFirestore());
    return notebook;
  }

  Future<void> updatePageCount(String id, int pageCount) async {
    await _col.doc(id).update({
      'pageCount': pageCount,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<void> toggleStar(NotebookModel notebook) async {
    await _col.doc(notebook.id).update({'isStarred': !notebook.isStarred});
  }

  Future<void> renameNotebook(String id, String newTitle) async {
    await _col.doc(id).update({
      'title': newTitle,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<NotebookModel> duplicateNotebook(NotebookModel source) async {
    return createNotebook(
      userId: source.userId,
      title: '${source.title} (Copy)',
      color: source.color,
      courseId: source.courseId,
      courseName: source.courseName,
    );
  }

  Future<void> deleteNotebook(String id) async {
    // Also delete all pages subcollection
    final pages = await _col.doc(id).collection(pagesCollection).get();
    final batch = _db.batch();
    for (final doc in pages.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_col.doc(id));
    await batch.commit();
  }

  // /// Delete all notebooks and their pages for a given user.
  // Future<void> deleteAllUserNotebooks(String userId) async {
  //   final query = await _col.where('userId', isEqualTo: userId).get();
  //   final batch = _db.batch();

  //   for (final notebookDoc in query.docs) {
  //     final pagesSnap = await notebookDoc.reference
  //         .collection(pagesCollection)
  //         .get();
  //     for (final pageDoc in pagesSnap.docs) {
  //       batch.delete(pageDoc.reference);
  //     }
  //     batch.delete(notebookDoc.reference);
  //   }

  //   await batch.commit();
  // }

  /// Simple connectivity check used before attempting Firestore writes.
  ///
  /// Returns `true` when we can resolve a well-known host, otherwise `false`.
  Future<bool> hasInternet() async {
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // ── Dedup helper for Classroom sync ──────────────────────────────────────

  /// Returns true if a notebook for [courseId] already exists for [userId].
  Future<bool> existsByCourseId(String userId, String courseId) async {
    final snap = await _col
        .where('userId', isEqualTo: userId)
        .where('courseId', isEqualTo: courseId)
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  Future<void> saveStrokes(String notebookId, int pageIndex, List<Map<String, dynamic>> strokes) async {
    await _col
        .doc(notebookId)
        .collection(pagesCollection)
        .doc('page_$pageIndex')
        .set({'strokes': strokes, 'updatedAt': Timestamp.now()}, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> loadStrokes(String notebookId, int pageIndex) async {
    final doc = await _col
        .doc(notebookId)
        .collection(pagesCollection)
        .doc('page_$pageIndex')
        .get();
    if (!doc.exists) return [];
    final data = doc.data()!;
    return List<Map<String, dynamic>>.from(data['strokes'] ?? []);
  }
}
