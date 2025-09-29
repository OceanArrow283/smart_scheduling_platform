import 'package:cloud_firestore/cloud_firestore.dart';

class AnnualCalendarPattern {
  final String id;
  final String patternName;
  // FirestoreのTimestampのリストを、DateTimeのSetに変換して保持する
  final Set<DateTime> lessonDays;

  AnnualCalendarPattern({
    required this.id,
    required this.patternName,
    required this.lessonDays,
  });

  factory AnnualCalendarPattern.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final dayList = (data['lessonDays'] as List<dynamic>? ?? [])
        .map((ts) => (ts as Timestamp).toDate())
        .toSet(); // Setに変換して、日付の検索を高速化

    return AnnualCalendarPattern(
      id: doc.id,
      patternName: data['patternName']?.toString() ?? '',
      lessonDays: dayList,
    );
  }
}
