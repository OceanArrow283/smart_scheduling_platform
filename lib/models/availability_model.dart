import 'package:cloud_firestore/cloud_firestore.dart';

// 誰が、どの講習期間に参加しているか」だけを管理するシンプルなモデル
class Availability {
  final String id; // ドキュメントID
  final String userId; // 講師または生徒のID
  final String userType; // 'instructor' または 'student'
  final String periodName; // "2025年 夏期講習" など
  final Timestamp updatedAt;

  Availability({
    required this.id,
    required this.userId,
    required this.userType,
    required this.periodName,
    required this.updatedAt,
  });

  factory Availability.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Availability(
      id: doc.id,
      userId: data['userId']?.toString() ?? '',
      userType: data['userType']?.toString() ?? '',
      periodName: data['periodName']?.toString() ?? '',
      updatedAt: (data['updatedAt'] is Timestamp)
          ? data['updatedAt']
          : Timestamp.now(),
    );
  }
}
