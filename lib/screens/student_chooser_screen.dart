import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart'; // groupByを使うために必要
import '../models/student_model.dart';
// ignore: unused_import
import '../models/grade_model.dart';
import '../providers/timetable_provider.dart';
// import 'student_timetable_screen.dart'; // 次のステップで作成
import 'student_timetable_screen.dart';

class StudentChooserScreen extends ConsumerWidget {
  const StudentChooserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 生徒と学年のデータを取得
    final studentsAsync = ref.watch(studentsProvider);
    final gradesAsync = ref.watch(gradesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('生徒を選択')),
      body: (studentsAsync.isLoading || gradesAsync.isLoading)
          ? const Center(child: CircularProgressIndicator())
          : (studentsAsync.hasError || gradesAsync.hasError)
          ? const Center(child: Text('データの読み込みに失敗しました'))
          : _buildGroupedList(
              context,
              studentsAsync.value!,
              gradesAsync.value!,
            ),
    );
  }

  Widget _buildGroupedList(
    BuildContext context,
    List<Student> students,
    List<Grade> grades,
  ) {
    // 生徒を学年IDでグループ化する
    final groupedStudents = groupBy(students, (Student s) => s.gradeId);

    // gradesリスト（orderIndexでソート済み）の順番でリストを作成
    return ListView.builder(
      itemCount: grades.length,
      itemBuilder: (context, index) {
        final grade = grades[index];
        // この学年に所属する生徒のリストを取得（誰もいなければ空のリスト）
        final studentsInGrade = groupedStudents[grade.id] ?? [];

        // この学年に生徒が一人もいなければ、何も表示しない
        if (studentsInGrade.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 学年名のヘッダー
            Padding(
              padding: const EdgeInsets.only(
                left: 16.0,
                top: 16.0,
                right: 16.0,
                bottom: 8.0,
              ),
              child: Text(
                grade.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
              ),
            ),
            // その学年の生徒リスト
            ...studentsInGrade.map((student) {
              return ListTile(
                title: Text(student.name),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => StudentTimetableScreen(
                        studentId: student.id,
                        studentName: student.name,
                      ),
                    ),
                  );
                },
              );
            }),
            const Divider(),
          ],
        );
      },
    );
  }
}
