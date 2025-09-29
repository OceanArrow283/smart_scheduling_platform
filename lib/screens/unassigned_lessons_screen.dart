import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:smart_scheduling_platform/providers/timetable_provider.dart';

import 'assign_lesson_screen.dart';
import 'package:cloud_functions/cloud_functions.dart';

class UnassignedLessonsScreen extends ConsumerStatefulWidget {
  const UnassignedLessonsScreen({super.key});

  @override
  ConsumerState<UnassignedLessonsScreen> createState() =>
      _UnassignedLessonsScreenState();
}

class _UnassignedLessonsScreenState
    extends ConsumerState<UnassignedLessonsScreen> {
  bool _isAssigning = false;

  Future<void> _runAutoAssignment() async {
    setState(() {
      _isAssigning = true;
    });
    try {
      final callable = FirebaseFunctions.instanceFor(
        region: 'us-central1',
      ).httpsCallable('autoAssignLessons');
      final result = await callable.call();
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('自動配置 結果'),
          content: Text(
            '${result.data['totalUnassigned']}件中、${result.data['assignedCount']}件の授業を配置しました。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } on FirebaseFunctionsException catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('エラー[${e.code}]: ${e.message}')));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('予期せぬエラーが発生しました: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isAssigning = false;
        });
      }
    }
  }

  Future<void> _deleteLesson(BuildContext context, String lessonId) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('授業の削除'),
          content: const Text('この未配置の授業を完全に削除しますか？\nこの操作は元に戻せません。'),
          actions: <Widget>[
            TextButton(
              child: const Text('キャンセル'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('はい、削除する'),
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
            .delete();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('授業を削除しました。')));
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('エラーが発生しました: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final unassignedLessons = ref.watch(unassignedLessonsProvider);
    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('未配置の授業一覧')),
      body: studentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('エラー: $err')),
        data: (students) {
          final studentMap = {for (var s in students) s.id: s.name};

          return subjectsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('エラー: $err')),
            data: (subjects) {
              final subjectMap = {for (var s in subjects) s.id: s.name};

              if (unassignedLessons.isEmpty) {
                return const Center(child: Text('未配置の授業はありません。'));
              }

              return ListView.builder(
                itemCount: unassignedLessons.length,
                itemBuilder: (context, index) {
                  final lesson = unassignedLessons[index];
                  final studentName = studentMap[lesson.studentId] ?? '不明な生徒';
                  final subjectName = subjectMap[lesson.subjectId] ?? '不明な科目';

                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: ListTile(
                      title: Text('$studentName さん'),
                      subtitle: Text('科目: $subjectName'),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) =>
                                AssignLessonScreen(lesson: lesson),
                          ),
                        );
                      },
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        tooltip: 'この授業を削除',
                        onPressed: () {
                          _deleteLesson(context, lesson.id);
                        },
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: unassignedLessons.isEmpty || _isAssigning
            ? null
            : _runAutoAssignment,
        label: const Text('自動配置を実行'),
        icon: _isAssigning
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.0,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.auto_awesome),
        tooltip: '全ての未配置授業を自動で配置します',
      ),
    );
  }
}
