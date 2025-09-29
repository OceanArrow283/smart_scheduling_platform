import 'package:cloud_firestore/cloud_firestore.dart';

class Lesson {
  final String id;
  final String attendanceStatus;
  final Timestamp createdAt;
  final String instructorId;
  final String lessonType;
  final String schoolId;
  final String studentId;
  final String subjectId;
  final Timestamp updatedAt;
  final DateTime? date;
  final String? timeslotId;
  final bool isOneOnOne;
  final int priority;

  Lesson({
    required this.id,
    required this.attendanceStatus,
    required this.createdAt,
    required this.instructorId,
    required this.lessonType,
    required this.schoolId,
    required this.studentId,
    required this.subjectId,
    required this.updatedAt,
    this.date,
    this.timeslotId,
    required this.isOneOnOne,
    required this.priority,
  });

  factory Lesson.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final dynamic dateData = data['date'];
    final DateTime? lessonDate = (dateData is Timestamp)
        ? dateData.toDate()
        : null;
    return Lesson(
      id: doc.id,
      attendanceStatus: data['attendanceStatus']?.toString() ?? '未実施',
      createdAt: (data['createdAt'] is Timestamp)
          ? data['createdAt']
          : Timestamp.now(),
      updatedAt: (data['updatedAt'] is Timestamp)
          ? data['updatedAt']
          : Timestamp.now(),
      date: lessonDate,
      instructorId: data['instructorId']?.toString() ?? '',
      lessonType: data['lessonType']?.toString() ?? '',
      schoolId: data['schoolId']?.toString() ?? '',
      studentId: data['studentId']?.toString() ?? '',
      subjectId: data['subjectId']?.toString() ?? '',
      timeslotId: data['timeslotId']?.toString(),
      isOneOnOne: data['isOneOnOne'] ?? true,
      priority: (data['priority'] as num?)?.toInt() ?? 99,
    );
  }
}
