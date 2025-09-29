import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ignore: unused_import
import '../models/instructor_model.dart';
import '../providers/timetable_provider.dart';
// import 'instructor_timetable_screen.dart'; // 次のステップで作成

class InstructorChooserScreen extends ConsumerWidget {
  const InstructorChooserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 講師データを取得
    final instructorsAsync = ref.watch(instructorsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('講師を選択')),
      body: instructorsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(child: Text('データの読み込みに失敗しました')),
        data: (instructors) {
          // TODO: 必要であれば、ここで講師をステータスなどでフィルタリング・ソートする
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
                  // TODO: ここから instructor_timetable_screen.dart へ instructor.id を渡して遷移する
                  print('選択された講師: ${instructor.name} (ID: ${instructor.id})');
                  // Navigator.of(context).push(MaterialPageRoute(
                  //   builder: (context) => InstructorTimetableScreen(instructorId: instructor.id),
                  // ));
                },
              );
            },
          );
        },
      ),
    );
  }
}
