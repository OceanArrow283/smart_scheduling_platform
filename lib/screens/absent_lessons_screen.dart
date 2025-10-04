import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';
// ignore: unused_import
import '../models/lesson_model.dart';
import '../providers/timetable_provider.dart';
import 'add_lesson_screen.dart'; // 振替授業の登録に再利用

// ... (import文は変更なし)

class AbsentLessonsScreen extends ConsumerWidget {
  const AbsentLessonsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ★ 変更: Providerから直接リストを受け取ります
    final absentLessons = ref.watch(absentLessonsProvider);

    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('欠席授業一覧')),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加

      body: (studentsAsync.isLoading || subjectsAsync.isLoading)
          // マスターデータの読み込み中はインジケータを表示
          ? const Center(child: CircularProgressIndicator())
          : (studentsAsync.hasError || subjectsAsync.hasError)
          ? const Center(child: Text('マスターデータの読み込みに失敗しました'))
          : (absentLessons.isEmpty)
          ? const Center(child: Text('対応が必要な欠席授業はありません。'))
          : ListView.builder(
              itemCount: absentLessons.length,
              itemBuilder: (context, index) {
                final lesson = absentLessons[index];
                // IDと名前の対応表を作成
                final studentMap = {
                  for (var s in studentsAsync.value!) s.id: s.name,
                };
                final subjectMap = {
                  for (var s in subjectsAsync.value!) s.id: s.name,
                };

                final studentName = studentMap[lesson.studentId] ?? '不明な生徒';
                final subjectName = subjectMap[lesson.subjectId] ?? '不明な科目';
                final lessonDate = lesson.date != null
                    ? DateFormat('yyyy/MM/dd').format(lesson.date!)
                    : '日時不明';

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: ListTile(
                    title: Text('$studentName さん - $subjectName'),
                    subtitle: Text('欠席日: $lessonDate'),
                    trailing: const Chip(
                      label: Text(
                        '振替を設定',
                        style: TextStyle(color: Colors.white),
                      ),
                      backgroundColor: Colors.blue,
                    ),
                    onTap: () {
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
            ),
    );
  }
}
