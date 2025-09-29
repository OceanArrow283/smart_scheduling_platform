import 'package:cloud_firestore/cloud_firestore.dart';

class Student {
  final String id;
  final String name;
  final String status;
  final String schoolId;
  final String gradeId;
  final Timestamp createdAt;
  final Timestamp updatedAt;

  Student({
    required this.id,
    required this.name,
    required this.status,
    required this.schoolId,
    required this.gradeId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Student.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return Student(
      id: doc.id,
      name: data['name']?.toString() ?? '名前未設定',
      status: data['status']?.toString() ?? '受講中',
      schoolId: data['schoolId']?.toString() ?? '',
      gradeId: data['gradeId']?.toString() ?? '',
      createdAt: (data['createdAt'] is Timestamp)
          ? data['createdAt']
          : Timestamp.now(),
      updatedAt: (data['updatedAt'] is Timestamp)
          ? data['updatedAt']
          : Timestamp.now(),
    );
  }
}
