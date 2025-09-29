import 'package:cloud_firestore/cloud_firestore.dart';

class School {
  final String id;
  final String name;
  final String annualCalendarPatternId;

  School({
    required this.id,
    required this.name,
    required this.annualCalendarPatternId,
  });

  factory School.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return School(
      id: doc.id,
      name: data['name']?.toString() ?? '',
      annualCalendarPatternId:
          data['annualCalendarPatternId']?.toString() ?? '',
    );
  }
}
