import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';
import '../models/lesson_model.dart';

// ★ 1. 計算結果を保持するための、新しいデータクラスを定義
class UtilizationReport {
  final int totalLessons; // 全授業数
  final int twoToOneGroups; // 1対2授業のコマ数
  final double rate; // 稼働率 (0.0 ~ 1.0)

  UtilizationReport({
    required this.totalLessons,
    required this.twoToOneGroups,
    required this.rate,
  });
}

// ★ 2. 特定の日付の稼働率を計算する、新しいProviderを定義
final utilizationReportProvider =
    FutureProvider.family<UtilizationReport, DateTime>((ref, date) async {
      // --- データ取得 ---
      final startOfDay = DateTime(date.year, date.month, date.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      final snapshot = await FirebaseFirestore.instance
          .collection('lessons')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('date', isLessThan: Timestamp.fromDate(endOfDay))
          .get();

      final lessons = snapshot.docs
          .map((doc) => Lesson.fromFirestore(doc))
          .toList();

      if (lessons.isEmpty) {
        return UtilizationReport(totalLessons: 0, twoToOneGroups: 0, rate: 0.0);
      }

      // --- 計算ロジック ---
      // 授業を「講師ID」と「コマID」の組み合わせでグループ化
      final groupedBySlot = groupBy(
        lessons,
        (Lesson l) => '${l.instructorId}_${l.timeslotId}',
      );

      int twoToOneGroups = 0;
      // 各グループの人数をチェック
      groupedBySlot.forEach((key, group) {
        if (group.length == 2) {
          twoToOneGroups++;
        }
      });

      final totalLessons = lessons.length;
      // 0で割るのを防ぐ
      final rate = totalLessons > 0
          ? (twoToOneGroups * 2.0 / totalLessons)
          : 0.0;

      return UtilizationReport(
        totalLessons: totalLessons,
        twoToOneGroups: twoToOneGroups,
        rate: rate,
      );
    });

// --- UI（画面）本体 ---
class ReportListScreen extends ConsumerStatefulWidget {
  const ReportListScreen({super.key});

  @override
  ConsumerState<ReportListScreen> createState() => _ReportListScreenState();
}

class _ReportListScreenState extends ConsumerState<ReportListScreen> {
  DateTime _selectedDate = DateTime.now();

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      locale: const Locale('ja', 'JP'),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 選択された日付を元に、稼働率を計算するProviderを監視
    final reportAsync = ref.watch(utilizationReportProvider(_selectedDate));

    return Scaffold(
      appBar: AppBar(title: const Text('稼働率レポート')),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加

      body: Column(
        children: [
          // --- 日付選択エリア ---
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat('yyyy年MM月dd日', 'ja_JP').format(_selectedDate),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                IconButton(
                  icon: const Icon(Icons.calendar_today),
                  onPressed: () => _selectDate(context),
                ),
              ],
            ),
          ),
          const Divider(),

          // --- レポート表示エリア ---
          Expanded(
            child: reportAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text('エラー: $err')),
              data: (report) {
                return Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Text(
                        '${(report.rate * 100).toStringAsFixed(1)} %',
                        style: Theme.of(context).textTheme.displayLarge
                            ?.copyWith(
                              color: Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '講師稼働率 (1対2授業の割合)',
                        style: TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 40),
                      // --- 詳細データ ---
                      ListTile(
                        leading: const Icon(Icons.people),
                        title: const Text('1対2授業のコマ数'),
                        trailing: Text(
                          '${report.twoToOneGroups} コマ',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.class_),
                        title: const Text('この日の全授業数'),
                        trailing: Text(
                          '${report.totalLessons} 件',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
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
