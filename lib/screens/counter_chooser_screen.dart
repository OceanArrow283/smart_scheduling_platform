// lib/screens/counter_chooser_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_scheduling_platform/models/student_model.dart';
import 'package:smart_scheduling_platform/providers/timetable_provider.dart';
import 'package:smart_scheduling_platform/screens/lesson_counter_screen.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';

class CounterChooserScreen extends ConsumerWidget {
  const CounterChooserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // まずは生徒リストのみ実装
    final studentsAsync = ref.watch(studentsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('集計対象を選択')),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加
      // TODO: 将来的に講師リストもタブで追加する
      body: studentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(child: Text('データの読み込みに失敗しました')),
        data: (students) {
          // '受講中'の生徒のみをリストアップ
          final activeStudents = students
              .where((s) => s.status == '受講中')
              .toList();

          if (activeStudents.isEmpty) {
            return const Center(child: Text('表示できる生徒がいません。'));
          }

          return ListView.builder(
            itemCount: activeStudents.length,
            itemBuilder: (context, index) {
              final student = activeStudents[index];
              return ListTile(
                title: Text(student.name),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  // タップしたら、その生徒のカウンター画面に遷移
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => LessonCounterScreen(
                        student: student, // studentオブジェクトを渡す
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
