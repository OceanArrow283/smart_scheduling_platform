import 'package:cloud_firestore/cloud_firestore.dart';

class RegularLessonRule {
  final String id;
  final String studentId;
  final String subjectId;
  final String instructorId;
  final String timeslotId;
  final int dayOfWeek; // 1:月曜日, 2:火曜日, ... 7:日曜日
  final DateTime startDate;
  final DateTime endDate;
  final Timestamp createdAt;

  RegularLessonRule({
    required this.id,
    required this.studentId,
    required this.subjectId,
    required this.instructorId,
    required this.timeslotId,
    required this.dayOfWeek,
    required this.startDate,
    required this.endDate,
    required this.createdAt,
  });

  factory RegularLessonRule.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
    // ★ ここが今回の修正の核です
    // ★ dayOfWeekがString型でもNumber型でも対応できるようにします
    int parsedDayOfWeek = 1; // デフォルト値
    final dynamic dayOfWeekData = data['dayOfWeek'];
    if (dayOfWeekData is int) {
      parsedDayOfWeek = dayOfWeekData;
    } else if (dayOfWeekData is String) {
      parsedDayOfWeek = int.tryParse(dayOfWeekData) ?? 1;
    } else if (dayOfWeekData is num) {
      parsedDayOfWeek = dayOfWeekData.toInt();
    }
    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

    return RegularLessonRule(
      id: doc.id,
      studentId: data['studentId']?.toString() ?? '',
      subjectId: data['subjectId']?.toString() ?? '',
      instructorId: data['instructorId']?.toString() ?? '',
      timeslotId: data['timeslotId']?.toString() ?? '',
      dayOfWeek: parsedDayOfWeek, // 安全に変換した値をセット
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (data['createdAt'] is Timestamp)
          ? data['createdAt']
          : Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'studentId': studentId,
      'subjectId': subjectId,
      'instructorId': instructorId,
      'timeslotId': timeslotId,
      'dayOfWeek': dayOfWeek,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'createdAt': createdAt,
    };
  }
}
