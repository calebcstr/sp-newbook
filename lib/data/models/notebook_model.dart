import 'package:cloud_firestore/cloud_firestore.dart';

class NotebookModel {
  final String id;
  final String userId;
  final String title;
  final String color;
  final String? courseId;       // null if manually created
  final String? courseName;
  final bool isStarred; // can be toggled on/off for any notebook
  final DateTime createdAt;
  final DateTime updatedAt;
  final int pageCount;

  const NotebookModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.color,
    this.courseId,
    this.courseName,
    this.isStarred = false,
    required this.createdAt,
    required this.updatedAt,
    this.pageCount = 1,
  });

  factory NotebookModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return NotebookModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? 'Untitled Notebook',
      color: data['color'] ?? '#4A90D9',
      courseId: data['courseId'],
      courseName: data['courseName'],
      isStarred: data['isStarred'] ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      pageCount: data['pageCount'] ?? 1,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'userId': userId,
    'title': title,
    'color': color,
    'courseId': courseId,
    'courseName': courseName,
    'isStarred': isStarred,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    'pageCount': pageCount,
  };

  NotebookModel copyWith({
    String? title,
    String? color,
    bool? isStarred,
    DateTime? updatedAt,
    int? pageCount,
  }) =>
      NotebookModel(
        id: id,
        userId: userId,
        title: title ?? this.title,
        color: color ?? this.color,
        courseId: courseId,
        courseName: courseName,
        isStarred: isStarred ?? this.isStarred,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        pageCount: pageCount ?? this.pageCount,
      );
}
