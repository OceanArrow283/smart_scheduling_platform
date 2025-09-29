import 'package:cloud_firestore/cloud_firestore.dart';

class CoursePeriod {
  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;

  CoursePeriod({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
  });

  factory CoursePeriod.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CoursePeriod(
      id: doc.id,
      name: data['name']?.toString() ?? '',
      // FirestoreのTimestampをDateTimeに安全に変換
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  // DartのオブジェクトをFirestoreに保存可能なMapに変換するメソッド
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
    };
  }
}
