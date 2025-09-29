// lib/screens/lesson_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:smart_scheduling_platform/screens/add_lesson_screen.dart';

import '../models/lesson_model.dart';
import '../providers/timetable_provider.dart';

// ★ 特定のIDの授業をリアルタイムで監視するProvider
final lessonStreamProvider = StreamProvider.autoDispose.family<Lesson, String>((
  ref,
  lessonId,
) {
  final docRef = FirebaseFirestore.instance.collection('lessons').doc(lessonId);
  return docRef.snapshots().map((snapshot) => Lesson.fromFirestore(snapshot));
});

class LessonDetailScreen extends ConsumerWidget {
  final String lessonId;

  const LessonDetailScreen({super.key, required this.lessonId});

  // 授業を「未配置」に戻すためのメソッド
  Future<void> _unassignLesson(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('確認'),
          content: const Text('本当にこの授業を「未配置」に戻しますか？\n時間割ボードから一時的に非表示になります。'),
          actions: <Widget>[
            TextButton(
              child: const Text('キャンセル'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            TextButton(
              child: const Text('はい、戻す'),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      try {
        await FirebaseFirestore.instance
            .collection('lessons')
            .doc(lessonId)
            .update({
              'instructorId': '', // 講師をリセット
              'timeslotId': null, // 時間帯をリセット
              'date': null, // 日付をリセット
              'updatedAt': FieldValue.serverTimestamp(),
            });

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('授業を未配置に戻しました。')));
        Navigator.of(context).pop();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('エラーが発生しました: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessonAsyncValue = ref.watch(lessonStreamProvider(lessonId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('授業の詳細・編集'),
        actions: [
          // ★ 編集ボタンを追加
          lessonAsyncValue.when(
            data: (lesson) => IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) =>
                        AddLessonScreen(originalLesson: lesson),
                  ),
                );
              },
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: lessonAsyncValue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('エラー: $err')),
        data: (lesson) {
          // ★ 各マスターデータを取得して、IDから名前に変換
          final students = ref.watch(studentsProvider).value ?? [];
          final subjects = ref.watch(subjectsProvider).value ?? [];
          final instructors = ref.watch(instructorsProvider).value ?? [];
          final timeslots = ref.watch(timeslotsProvider).value ?? [];

          final studentMap = {for (var s in students) s.id: s.name};
          final subjectMap = {for (var s in subjects) s.id: s.name};
          final instructorMap = {for (var i in instructors) i.id: i.name};
          final timeslotMap = {for (var t in timeslots) t.id: t.name};

          final studentName = studentMap[lesson.studentId] ?? '（未設定）';
          final subjectName = subjectMap[lesson.subjectId] ?? '（未設定）';
          final instructorName = instructorMap[lesson.instructorId] ?? '（未設定）';
          final dateStr = lesson.date != null
              ? DateFormat('yyyy/MM/dd (E)', 'ja_JP').format(lesson.date!)
              : '（未設定）';
          final timeslotStr = timeslotMap[lesson.timeslotId] ?? '（未設定）';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDetailCard('基本情報', [
                  _buildDetailRow('生徒:', studentName),
                  _buildDetailRow('科目:', subjectName),
                ]),
                const SizedBox(height: 16),
                _buildDetailCard('日時・担当', [
                  _buildDetailRow('日付:', dateStr),
                  _buildDetailRow('時間帯:', timeslotStr),
                  _buildDetailRow('担当講師:', instructorName),
                ]),
                const SizedBox(height: 16),
                _buildDetailCard('出欠ステータス', [
                  _buildDetailRow('状態:', lesson.attendanceStatus),
                ]),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  icon: const Icon(Icons.undo),
                  label: const Text('未配置に戻す'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _unassignLesson(context, ref),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ★ UIをきれいにするためのヘルパーウィジェット
  Widget _buildDetailCard(String title, List<Widget> children) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Divider(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }

  // ★ UIをきれいにするためのヘルパーウィジェット
  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600])),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
