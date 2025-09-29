import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
// ignore: unused_import
import '../models/lesson_model.dart';
import '../providers/timetable_provider.dart';
import 'add_lesson_screen.dart'; // 振替授業の登録に再利用

class AbsentLessonsScreen extends ConsumerWidget {
  const AbsentLessonsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final absentLessonsAsync = ref.watch(absentLessonsProvider);
    // IDを名前に変換するために、他のマスターデータも取得
    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('欠席授業一覧')),
      body: absentLessonsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('エラー: $err')),
        data: (lessons) {
          if (lessons.isEmpty) {
            return const Center(child: Text('対応が必要な欠席授業はありません。'));
          }

          // マスターデータが読み込めるまで待機
          if (studentsAsync.isLoading || subjectsAsync.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          // IDと名前の対応表を作成
          final studentMap = {for (var s in studentsAsync.value!) s.id: s.name};
          final subjectMap = {for (var s in subjectsAsync.value!) s.id: s.name};

          return ListView.builder(
            itemCount: lessons.length,
            itemBuilder: (context, index) {
              final lesson = lessons[index];
              final studentName = studentMap[lesson.studentId] ?? '不明な生徒';
              final subjectName = subjectMap[lesson.subjectId] ?? '不明な科目';
              final lessonDate = lesson.date != null
                  ? DateFormat('yyyy/MM/dd').format(lesson.date!)
                  : '日時不明';

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: ListTile(
                  title: Text('$studentName さん - $subjectName'),
                  subtitle: Text('欠席日: $lessonDate'),
                  trailing: const Chip(
                    label: Text('振替を設定', style: TextStyle(color: Colors.white)),
                    backgroundColor: Colors.blue,
                  ),
                  onTap: () {
                    // 単発授業作成画面に、元の授業データを渡して移動する
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            AddLessonScreen(originalLesson: lesson),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
