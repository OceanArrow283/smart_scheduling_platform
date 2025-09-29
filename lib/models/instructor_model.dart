import 'package:cloud_firestore/cloud_firestore.dart';

class Instructor {
  final String id;
  final String name;
  final String status;
  final List<String> teachableSubjectIds;
  final Timestamp createdAt;
  final Timestamp updatedAt;

  Instructor({
    required this.id,
    required this.name,
    required this.status,
    required this.teachableSubjectIds,
    required this.createdAt,
    required this.updatedAt,
  });

  // どのようなデータが来てもクラッシュしない、堅牢なファクトリコンストラクタ
  factory Instructor.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return Instructor(
      id: doc.id,
      // ?.toString()と??を使い、もしデータがnullなら安全なデフォルト値を設定
      name: data['name']?.toString() ?? '名前未設定',
      status: data['status']?.toString() ?? '勤務',
      // Firestoreの配列を安全にDartのList<String>に変換
      teachableSubjectIds: List<String>.from(data['teachableSubjectIds'] ?? []),
      // Timestamp型も、もしデータがなければ現在時刻を安全に設定
      createdAt: (data['createdAt'] is Timestamp)
          ? data['createdAt']
          : Timestamp.now(),
      updatedAt: (data['updatedAt'] is Timestamp)
          ? data['updatedAt']
          : Timestamp.now(),
    );
  }
}
