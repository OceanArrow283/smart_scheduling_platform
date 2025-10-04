import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';

import '../models/instructor_model.dart';
import '../providers/timetable_provider.dart';
import 'instructor_timetable_screen.dart'; // ★ 作成済みのファイルをインポート

class InstructorChooserScreen extends ConsumerWidget {
  const InstructorChooserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final instructorsAsync = ref.watch(instructorsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('講師を選択')),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加

      body: instructorsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(child: Text('データの読み込みに失敗しました')),
        data: (instructors) {
          // '勤務'ステータスの講師のみをリストアップ
          final activeInstructors = instructors
              .where((i) => i.status == '勤務')
              .toList();

          if (activeInstructors.isEmpty) {
            return const Center(child: Text('表示できる講師がいません。'));
          }

          return ListView.builder(
            itemCount: activeInstructors.length,
            itemBuilder: (context, index) {
              final instructor = activeInstructors[index];
              return ListTile(
                title: Text(instructor.name),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  // --- ▼▼▼ ここを修正 ▼▼▼ ---
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => InstructorTimetableScreen(
                        instructor: instructor, // instructorオブジェクトを渡す
                      ),
                    ),
                  );
                  // --- ▲▲▲ ここまで ▲▲▲ ---
                },
              );
            },
          );
        },
      ),
    );
  }
}
