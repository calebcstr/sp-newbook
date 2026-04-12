import 'package:cloud_firestore/cloud_firestore.dart';

class DocumentModel {
  final String id;
  final String userId;
  final String title;
  final String localPath;
  final String folderName;
  final String? courseId;
  final String? courseName;
  final String? driveFileId;
  final bool isStarred;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DocumentModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.localPath,
    required this.folderName,
    this.courseId,
    this.courseName,
    this.driveFileId,
    this.isStarred = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DocumentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DocumentModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? 'Untitled Document',
      localPath: data['localPath'] ?? '',
      folderName: data['folderName'] ?? 'General',
      courseId: data['courseId'],
      courseName: data['courseName'],
      driveFileId: data['driveFileId'],
      isStarred: data['isStarred'] ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'title': title,
        'localPath': localPath,
        'folderName': folderName,
        'courseId': courseId,
        'courseName': courseName,
        'driveFileId': driveFileId,
        'isStarred': isStarred,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      };

  DocumentModel copyWith({
    String? title,
    String? localPath,
    String? folderName,
    bool? isStarred,
    DateTime? updatedAt,
  }) =>
      DocumentModel(
        id: id,
        userId: userId,
        title: title ?? this.title,
        localPath: localPath ?? this.localPath,
        folderName: folderName ?? this.folderName,
        courseId: courseId,
        courseName: courseName,
        driveFileId: driveFileId,
        isStarred: isStarred ?? this.isStarred,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}