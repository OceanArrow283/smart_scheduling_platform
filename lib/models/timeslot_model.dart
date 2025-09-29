import 'package:cloud_firestore/cloud_firestore.dart';

class Timeslot {
  final String id;
  final String name;
  final String startTime;
  final String endTime;
  final num orderIndex;

  Timeslot({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.orderIndex,
  });

  factory Timeslot.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Timeslot(
      id: doc.id,
      name: data['name']?.toString() ?? '名称未設定',
      startTime: data['startTime']?.toString() ?? '00:00',
      endTime: data['endTime']?.toString() ?? '00:00',
      orderIndex: (data['orderIndex'] as num?)?.toInt() ?? 99,
    );
  }
}
