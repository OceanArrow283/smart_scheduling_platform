import 'package:cloud_firestore/cloud_firestore.dart';

class Grade {
  final String id;
  final String name;
  final int orderIndex;

  Grade({required this.id, required this.name, required this.orderIndex});

  // FirestoreのデータからGradeオブジェクトを安全に作成するためのファクトリコンストラクタ
  factory Grade.fromFirestore(DocumentSnapshot doc) {
    // データがnullの場合でもクラッシュしないように、空のMapをデフォルト値とする
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return Grade(
      id: doc.id,
      // 各フィールドがnullの場合でも、安全なデフォルト値を設定する
      name: data['name']?.toString() ?? '学年未設定',
      orderIndex: (data['orderIndex'] as num?)?.toInt() ?? 99,
    );
  }
}
