import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart'; // group By を使うために必要
import 'package:smart_scheduling_platform/models/student_model.dart';
import 'package:smart_scheduling_platform/providers/counter_provider.dart';
import 'package:smart_scheduling_platform/providers/timetable_provider.dart';
import 'package:smart_scheduling_platform/models/subject_model.dart'; // ★ 科目モデルを追加

class LessonCounterScreen extends ConsumerWidget {
  final Student student;

  const LessonCounterScreen({super.key, required this.student});

  // --- ▼▼▼ ここからメソッドを4つ追加 ▼▼▼ ---

  // 前の期間へ移動する
  void _goToPreviousPeriod(WidgetRef ref) {
    final periodType = ref.read(counterPeriodTypeProvider);
    final currentDate = ref.read(counterSelectedDateProvider);
    if (periodType == CounterPeriodType.monthly) {
      ref.read(counterSelectedDateProvider.notifier).state = DateTime(
        currentDate.year,
        currentDate.month - 1,
        1,
      );
    } else if (periodType == CounterPeriodType.yearly) {
      ref.read(counterSelectedDateProvider.notifier).state = DateTime(
        currentDate.year - 1,
        currentDate.month,
        1,
      );
    }
  }

  // 次の期間へ移動する
  void _goToNextPeriod(WidgetRef ref) {
    final periodType = ref.read(counterPeriodTypeProvider);
    final currentDate = ref.read(counterSelectedDateProvider);
    if (periodType == CounterPeriodType.monthly) {
      ref.read(counterSelectedDateProvider.notifier).state = DateTime(
        currentDate.year,
        currentDate.month + 1,
        1,
      );
    } else if (periodType == CounterPeriodType.yearly) {
      ref.read(counterSelectedDateProvider.notifier).state = DateTime(
        currentDate.year + 1,
        currentDate.month,
        1,
      );
    }
  }

  // 現在の期間を文字列として表示する
  String _getPeriodText(CounterPeriodType periodType, DateTime selectedDate) {
    if (periodType == CounterPeriodType.monthly) {
      return DateFormat('yyyy年 M月').format(selectedDate);
    } else if (periodType == CounterPeriodType.yearly) {
      int year = selectedDate.month >= 4
          ? selectedDate.year
          : selectedDate.year - 1;
      return '$year年度';
    }
    return '講習期間'; // 講習期間は後で実装
  }

  // 集計結果を表示するウィジェット
  Widget _buildCountDetails(
    BuildContext context,
    List<dynamic> counts,
    Map<String, String> nameMap,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: counts.map((item) {
        final name = nameMap[item['key']] ?? '不明';
        final count = item['count'];
        return Padding(
          padding: const EdgeInsets.only(left: 16.0, top: 4.0),
          child: Text(
            '$name: $count 回',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        );
      }).toList(),
    );
  }
  // --- ▲▲▲ ここまでメソッドを4つ追加 ▲▲▲ ---

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periodType = ref.watch(counterPeriodTypeProvider);
    final selectedDate = ref.watch(counterSelectedDateProvider);
    final dateRange = ref.watch(counterDateRangeProvider);
    final lessonsAsync = ref.watch(
      lessonsForStudentProvider((studentId: student.id, range: dateRange)),
    );
    final subjectsAsync = ref.watch(subjectsProvider); // ★ 科目マスターを取得

    return Scaffold(
      appBar: AppBar(title: Text('${student.name}さんの授業回数')),
      body: Column(
        children: [
          // --- 期間選択タブ ---
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: SegmentedButton<CounterPeriodType>(
              segments: const [
                ButtonSegment(
                  value: CounterPeriodType.monthly,
                  label: Text('月別'),
                ),
                ButtonSegment(
                  value: CounterPeriodType.yearly,
                  label: Text('年度別'),
                ),
                ButtonSegment(
                  value: CounterPeriodType.coursePeriod,
                  label: Text('講習期間別'),
                ),
              ],
              selected: {periodType},
              onSelectionChanged: (newSelection) {
                ref.read(counterPeriodTypeProvider.notifier).state =
                    newSelection.first;
              },
            ),
          ),

          // --- ▼▼▼ 年月ナビゲーションを実装 ▼▼▼ ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _goToPreviousPeriod(ref),
                ),
                Text(
                  _getPeriodText(periodType, selectedDate),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _goToNextPeriod(ref),
                ),
              ],
            ),
          ),

          // --- ▲▲▲ 年月ナビゲーションを実装 ▲▲▲ ---
          const Divider(),

          // --- 集計結果表示エリア ---
          Expanded(
            child: lessonsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, s) => Center(child: Text('エラー: $e')),
              data: (lessons) {
                if (lessons.isEmpty) {
                  return const Center(child: Text('対象期間の授業データはありません。'));
                }

                // --- ▼▼▼ 集計ロジックを実装 ▼▼▼ ---
                final totalCount = lessons.length;

                // 授業タイプ別に集計
                final countByType = groupBy(lessons, (l) => l.lessonType)
                    .map((key, value) => MapEntry(key, value.length))
                    .entries
                    .map((e) => {'key': e.key, 'count': e.value})
                    .toList();

                // 科目別に集計
                final countBySubject = groupBy(lessons, (l) => l.subjectId)
                    .map((key, value) => MapEntry(key, value.length))
                    .entries
                    .map((e) => {'key': e.key, 'count': e.value})
                    .toList();

                // 科目IDと科目名を対応させるMap
                final subjectMap = subjectsAsync.maybeWhen(
                  data: (subjects) => {for (var s in subjects) s.id: s.name},
                  orElse: () => <String, String>{},
                );
                // --- ▲▲▲ 集計ロジックを実装 ▲▲▲ ---

                return SingleChildScrollView(
                  // ★ スクロール可能にする
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '集計期間: ${DateFormat('yyyy/MM/dd').format(dateRange.start)} - ${DateFormat('yyyy/MM/dd').format(dateRange.end.subtract(const Duration(days: 1)))}',
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '総授業回数: $totalCount 回',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const Divider(height: 32),

                        // --- ▼▼▼ 集計結果の表示 ▼▼▼ ---
                        const Text(
                          '【種類別内訳】',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        _buildCountDetails(context, countByType, {
                          '通常': '通常',
                          '講習': '講習',
                          '振替': '振替',
                        }),

                        const SizedBox(height: 24),

                        const Text(
                          '【科目別内訳】',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        _buildCountDetails(context, countBySubject, subjectMap),
                        // --- ▲▲▲ 集計結果の表示 ▲▲▲ ---
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
