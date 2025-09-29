// lib/screens/application_list_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/annual_calendar_pattern_model.dart';
import '../models/course_application_model.dart';
import '../models/regular_lesson_rule_model.dart';
import '../models/school_model.dart';
import '../models/student_model.dart';
import '../providers/timetable_provider.dart';

class ApplicationListScreen extends ConsumerStatefulWidget {
  const ApplicationListScreen({super.key});

  @override
  ConsumerState<ApplicationListScreen> createState() =>
      _ApplicationListScreenState();
}

class _ApplicationListScreenState extends ConsumerState<ApplicationListScreen> {
  final Set<String> _generatingAppIds = {};
  final Set<String> _generatingRuleIds = {};

  // --- 講習申し込みからの授業生成メソッド ---
  Future<void> _generateLessonsFromApp(CourseApplication app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('授業の生成'),
        content: const Text('この申し込みから未配置の授業を生成しますか？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('はい、生成する'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _generatingAppIds.add(app.id);
    });

    try {
      final repository = ref.read(timetableRepositoryProvider);
      await repository.createLessonsFromApplication(app);

      // 生成成功 → 削除するか確認
      final deleteConfirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('申し込みの削除'),
          content: const Text('授業を生成しました。この申し込みを削除しますか？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('残す'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('削除する'),
            ),
          ],
        ),
      );

      if (deleteConfirmed == true) {
        await FirebaseFirestore.instance
            .collection('course_applications') // ← 保存先と同じにする
            .doc(app.id)
            .delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('未配置授業を生成し、申し込みを削除しました。'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('未配置授業を生成しました。（申し込みは残しました）'),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('エラーが発生しました: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _generatingAppIds.remove(app.id);
        });
      }
    }
  }

  // --- 通常授業ルールから授業を生成するメソッド ---
  Future<void> _generateLessonsFromRule(
    RegularLessonRule rule,
    List<Student> allStudents,
    List<School> allSchools,
    List<AnnualCalendarPattern> allPatterns,
  ) async {
    setState(() {
      _generatingRuleIds.add(rule.id);
    });

    try {
      final student = allStudents.firstWhere((s) => s.id == rule.studentId);
      final school = allSchools.firstWhere((s) => s.id == student.schoolId);
      final pattern = allPatterns.firstWhere(
        (p) => p.id == school.annualCalendarPatternId,
      );

      final List<DateTime> lessonDates = [];
      for (
        var day = rule.startDate;
        day.isBefore(rule.endDate.add(const Duration(days: 1)));
        day = day.add(const Duration(days: 1))
      ) {
        if (day.weekday == rule.dayOfWeek &&
            pattern.lessonDays.any((lessonDay) => isSameDay(lessonDay, day))) {
          lessonDates.add(day);
        }
      }

      if (lessonDates.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('この条件で生成できる授業がありませんでした。'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('授業の生成'),
          content: Text(
            '${lessonDates.length}件の授業を生成します。よろしいですか？\n'
            '期間: ${DateFormat('yyyy/MM/dd').format(rule.startDate)} ~ ${DateFormat('yyyy/MM/dd').format(rule.endDate)}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('はい、生成する'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      final repository = ref.read(timetableRepositoryProvider);
      await repository.createLessonsFromRule(rule, lessonDates);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('通常授業を生成しました。「時間割ボード」で確認してください。'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('エラーが発生しました: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _generatingRuleIds.remove(rule.id);
        });
      }
    }
  }

  // isSameDayヘルパー関数
  bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final applicationsAsync = ref.watch(courseApplicationsProvider);
    final rulesAsync = ref.watch(regularLessonRulesProvider);
    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);
    final periodsAsync = ref.watch(coursePeriodsProvider);
    final instructorsAsync = ref.watch(instructorsProvider);
    final timeslotsAsync = ref.watch(timeslotsProvider);
    final schoolsAsync = ref.watch(schoolsProvider);
    final patternsAsync = ref.watch(annualCalendarPatternsProvider);

    final isLoading =
        applicationsAsync.isLoading ||
        rulesAsync.isLoading ||
        studentsAsync.isLoading ||
        subjectsAsync.isLoading ||
        periodsAsync.isLoading ||
        instructorsAsync.isLoading ||
        timeslotsAsync.isLoading ||
        schoolsAsync.isLoading ||
        patternsAsync.isLoading;
    final hasError =
        applicationsAsync.hasError ||
        rulesAsync.hasError ||
        studentsAsync.hasError ||
        subjectsAsync.hasError ||
        periodsAsync.hasError ||
        instructorsAsync.hasError ||
        timeslotsAsync.hasError ||
        schoolsAsync.hasError ||
        patternsAsync.hasError;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('申し込み・ルール管理'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.school), text: '講習申し込み'),
              Tab(icon: Icon(Icons.event_repeat), text: '通常授業ルール'),
            ],
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : hasError
            ? const Center(child: Text('データの読み込み中にエラーが発生しました'))
            : TabBarView(
                children: [
                  _buildApplicationsList(
                    applicationsAsync.value ?? [],
                    {for (var s in studentsAsync.value!) s.id: s.name},
                    {for (var p in periodsAsync.value!) p.id: p.name},
                    {for (var s in subjectsAsync.value!) s.id: s.name},
                  ),
                  _buildRulesList(
                    rulesAsync.value ?? [],
                    studentsAsync.value ?? [],
                    schoolsAsync.value ?? [],
                    patternsAsync.value ?? [],
                    {for (var i in instructorsAsync.value!) i.id: i.name},
                    {for (var s in subjectsAsync.value!) s.id: s.name},
                    {for (var t in timeslotsAsync.value!) t.id: t.name},
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildApplicationsList(
    List<CourseApplication> apps,
    Map<String, String> studentMap,
    Map<String, String> periodMap,
    Map<String, String> subjectMap,
  ) {
    if (apps.isEmpty) return const Center(child: Text('講習の申し込みがありません。'));

    return ListView.builder(
      itemCount: apps.length,
      itemBuilder: (context, index) {
        final app = apps[index];
        final isGenerating = _generatingAppIds.contains(app.id);
        final studentName = studentMap[app.studentId] ?? '不明な生徒';
        final periodName = periodMap[app.coursePeriodId] ?? '不明な期間';
        final subjectsText = app.subjects
            .map((s) => '${subjectMap[s.subjectId] ?? "不明な科目"} ${s.count}回')
            .join(', ');

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            title: Text('$studentName さん - $periodName'),
            subtitle: Text(subjectsText),
            trailing: isGenerating
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: () => _generateLessonsFromApp(app),
                    child: const Text('授業を生成'),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildRulesList(
    List<RegularLessonRule> rules,
    List<Student> allStudents,
    List<School> allSchools,
    List<AnnualCalendarPattern> allPatterns,
    Map<String, String> instructorMap,
    Map<String, String> subjectMap,
    Map<String, String> timeslotMap,
  ) {
    if (rules.isEmpty) return const Center(child: Text('通常授業のルールがありません。'));
    const List<String> weekdays = ['月', '火', '水', '木', '金', '土', '日'];

    return ListView.builder(
      itemCount: rules.length,
      itemBuilder: (context, index) {
        final rule = rules[index];
        final isGenerating = _generatingRuleIds.contains(rule.id);
        final studentName = allStudents
            .firstWhere(
              (s) => s.id == rule.studentId,
              orElse: () => Student(
                id: '',
                name: '不明な生徒',
                status: '',
                schoolId: '',
                gradeId: '',
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now(),
              ),
            )
            .name;
        final instructorName = instructorMap[rule.instructorId] ?? '不明な講師';
        final subjectName = subjectMap[rule.subjectId] ?? '不明な科目';
        final timeslotName = timeslotMap[rule.timeslotId] ?? '不明なコマ';
        final dayOfWeek = weekdays[rule.dayOfWeek - 1];

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            title: Text('$studentName さん ($instructorName)'),
            subtitle: Text('毎週$dayOfWeek曜日 $timeslotName - $subjectName'),
            trailing: isGenerating
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: () => _generateLessonsFromRule(
                      rule,
                      allStudents,
                      allSchools,
                      allPatterns,
                    ),
                    child: const Text('授業を生成'),
                  ),
          ),
        );
      },
    );
  }
}
