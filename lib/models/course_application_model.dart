import 'package:cloud_firestore/cloud_firestore.dart';
// ★ 1. 新しいフィールドを追加

// 申し込み内の「科目と回数」のセットを表すクラス
class SubjectCount {
  final String subjectId;
  final int count;

  SubjectCount({required this.subjectId, required this.count});

  // Firestoreに保存するためのMapに変換
  Map<String, dynamic> toMap() {
    return {'subjectId': subjectId, 'count': count};
  }

  // FirestoreのMapから復元
  factory SubjectCount.fromMap(Map<String, dynamic> map) {
    return SubjectCount(
      subjectId: map['subjectId'] ?? '',
      count: map['count'] ?? 0,
    );
  }
}

// 講習申し込み全体のデータを表すクラス
class CourseApplication {
  final String id;
  final String studentId;
  final String coursePeriodId;
  final List<SubjectCount> subjects;
  final Timestamp createdAt;

  // ★ 1. 新しいフィールドを追加
  final bool isOneOnOneHope; // 1対1希望か
  final String? preferredInstructorId; // 希望講師のID (希望なしの場合はnull)
  final int priority; // 優先度 (例: 1が高い)
  final String status;
  CourseApplication({
    required this.id,
    required this.studentId,
    required this.coursePeriodId,
    required this.subjects,
    required this.createdAt,
    // ★ 2. コンストラクタに新しいフィールドを必須項目として追加
    required this.isOneOnOneHope,
    this.preferredInstructorId,
    required this.priority,
    required this.status,
  });

  factory CourseApplication.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final subjectsList = (data['subjects'] as List<dynamic>? ?? [])
        .map((item) => SubjectCount.fromMap(item as Map<String, dynamic>))
        .toList();

    return CourseApplication(
      id: doc.id,
      studentId: data['studentId'] ?? '',
      coursePeriodId: data['coursePeriodId'] ?? '',
      subjects: subjectsList,
      createdAt: (data['createdAt'] is Timestamp)
          ? data['createdAt']
          : Timestamp.now(),
      // ★ 3. Firestoreからのデータ変換ロジックを追加
      isOneOnOneHope: data['isOneOnOneHope'] ?? false,
      preferredInstructorId: data['preferredInstructorId'], // nullの可能性あり
      priority: (data['priority'] as num?)?.toInt() ?? 99, // デフォルトは低い優先度
      status: data['status']?.toString() ?? 'pending',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'studentId': studentId,
      'coursePeriodId': coursePeriodId,
      'subjects': subjects.map((s) => s.toMap()).toList(),
      'createdAt': createdAt,
      // ★ 4. Firestoreに保存するデータに新しいフィールドを追加
      'isOneOnOneHope': isOneOnOneHope,
      'preferredInstructorId': preferredInstructorId,
      'priority': priority,
      'status': status,
    };
  }
}
