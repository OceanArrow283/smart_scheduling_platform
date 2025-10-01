import 'package:cloud_firestore/cloud_firestore.dart';

// 特定の1日の可能時間データを表すモデル
class DailyAvailability {
  final String id; // ドキュメントID (例: "2025-08-01")
  final DateTime date;
  final List<String> availableSlotIds; // その日に可能な時間帯(Timeslot)のIDリスト
  final String userId; // ★ 追加: このデータが誰のものかを示すID

  DailyAvailability({
    required this.id,
    required this.date,
    required this.availableSlotIds,
    required this.userId, // ★ 追加
  });

  factory DailyAvailability.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return DailyAvailability(
      id: doc.id,
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      availableSlotIds: List<String>.from(data['availableSlotIds'] ?? []),
      userId: data['userId']?.toString() ?? '',
    );
  }
}
