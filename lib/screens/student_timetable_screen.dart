import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ignore: unused_import
import 'package:syncfusion_flutter_calendar/calendar.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart'; // firstWhereOrNull のために必要
// ignore: unused_import
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/lesson_model.dart';
// ignore: unused_import
import '../models/timeslot_model.dart';
import '../models/subject_model.dart';
import '../models/instructor_model.dart';
import '../providers/timetable_provider.dart';

class StudentTimetableScreen extends ConsumerStatefulWidget {
  final String studentId;
  final String studentName;

  const StudentTimetableScreen({
    super.key,
    required this.studentId,
    required this.studentName,
  });

  @override
  ConsumerState<StudentTimetableScreen> createState() =>
      _StudentTimetableScreenState();
}

class _StudentTimetableScreenState
    extends ConsumerState<StudentTimetableScreen> {
  late DateTime _focusedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedDate = now.subtract(Duration(days: now.weekday - 1));
  }

  void _goToPreviousWeek() => setState(
    () => _focusedDate = _focusedDate.subtract(const Duration(days: 7)),
  );
  void _goToNextWeek() =>
      setState(() => _focusedDate = _focusedDate.add(const Duration(days: 7)));

  @override
  Widget build(BuildContext context) {
    final weekDays = List.generate(
      7,
      (index) => _focusedDate.add(Duration(days: index)),
    );
    final weekFormatter = DateFormat('M/d');
    const dayHeaders = ['月', '火', '水', '木', '金', '土', '日'];

    return Scaffold(
      appBar: AppBar(title: Text('${widget.studentName} さんの時間割')),
      body: Row(
        children: [
          Expanded(
            flex: 7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _goToPreviousWeek,
                      ),
                      Text(
                        '${weekFormatter.format(weekDays.first)} - ${weekFormatter.format(weekDays.last)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _goToNextWeek,
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    const SizedBox(width: 80),
                    ...List.generate(
                      7,
                      (index) => Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          alignment: Alignment.center,
                          child: Text(
                            dayHeaders[index],
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(
                  child: _buildTimetableGrid(
                    DateTimeRange(start: weekDays.first, end: weekDays.last),
                  ),
                ),
              ],
            ),
          ),
          Expanded(flex: 3, child: _buildTaskPanel(widget.studentId)),
        ],
      ),
    );
  }

  Widget _buildTimetableGrid(DateTimeRange weekDateRange) {
    final timeslotsAsync = ref.watch(timeslotsProvider);
    final weeklyLessonsAsync = ref.watch(
      weeklyLessonsProvider((widget.studentId, weekDateRange)),
    );
    final subjectsAsync = ref.watch(subjectsProvider);
    final instructorsAsync = ref.watch(instructorsProvider);

    return timeslotsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, s) => const Center(child: Text('コマ情報の読込エラー')),
      data: (timeslots) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 80,
              child: Column(
                children: timeslots
                    .map(
                      (ts) => Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(color: Colors.grey[300]!),
                            ),
                          ),
                          child: Text(
                            '${ts.name}\n${ts.startTime}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            Expanded(
              child: weeklyLessonsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ), // 授業データもロード中を表示
                error: (e, s) => const Center(child: Text('授業データの読込エラー')),
                data: (lessons) {
                  final lessonMap = {
                    for (var l in lessons)
                      if (l.date != null) // dateがnullでないことを確認
                        '${l.date!.weekday}_${l.timeslotId}': l,
                  };

                  return Column(
                    children: timeslots.map((ts) {
                      return Expanded(
                        child: Row(
                          children: List.generate(7, (dayIndex) {
                            final dayOfWeek = dayIndex + 1;
                            final lesson = lessonMap['${dayOfWeek}_${ts.id}'];

                            return Expanded(
                              child: Container(
                                margin: const EdgeInsets.all(1),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey[200]!),
                                ),
                                child: lesson != null
                                    ? _buildLessonCell(
                                        lesson,
                                        subjectsAsync.value ?? [],
                                        instructorsAsync.value ?? [],
                                      )
                                    : null, // 空のセル
                              ),
                            );
                          }),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLessonCell(
    Lesson lesson,
    List<Subject> allSubjects,
    List<Instructor> allInstructors,
  ) {
    final subjectName =
        allSubjects.firstWhereOrNull((s) => s.id == lesson.subjectId)?.name ??
        '不明';
    final instructorName =
        allInstructors
            .firstWhereOrNull((i) => i.id == lesson.instructorId)
            ?.name ??
        '不明';
    return Tooltip(
      message: '$subjectName\n担当: $instructorName',
      child: Material(
        color: Colors.blue[100],
        child: InkWell(
          onTap: () {
            /* TODO: 授業詳細画面へ */
          },
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(2.0),
              child: Text(
                '$subjectName\n($instructorName)',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.black87),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTaskPanel(String studentId) {
    final studentLessonsAsync = ref.watch(studentLessonsProvider(studentId));
    final subjectsAsync = ref.watch(subjectsProvider);

    return Container(
      color: Colors.grey[100],
      child: studentLessonsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => const Center(child: Text('タスク読込エラー')),
        data: (lessons) {
          final unassignedLessons = lessons
              .where((l) => l.date == null)
              .toList();
          final absentLessons = lessons
              .where((l) => l.attendanceStatus == '欠席')
              .toList();

          return DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  labelColor: Colors.black,
                  tabs: [
                    Tab(text: '未配置'),
                    Tab(text: '欠席(要振替)'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildTaskList(
                        unassignedLessons,
                        subjectsAsync.value ?? [],
                      ),
                      _buildTaskList(absentLessons, subjectsAsync.value ?? []),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTaskList(List<Lesson> lessons, List<Subject> allSubjects) {
    if (lessons.isEmpty) return const Center(child: Text('タスクはありません'));
    final subjectMap = {for (var s in allSubjects) s.id: s.name};
    return ListView.builder(
      itemCount: lessons.length,
      itemBuilder: (context, index) {
        final lesson = lessons[index];
        final subjectName = subjectMap[lesson.subjectId] ?? '不明な科目';
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: ListTile(
            title: Text(subjectName),
            subtitle: lesson.date != null
                ? Text('欠席日: ${DateFormat('MM/dd').format(lesson.date!)}')
                : const Text('日時・講師 未定'),
            onTap: () {},
          ),
        );
      },
    );
  }
}
