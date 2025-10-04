// lib/screens/instructor_timetable_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// 必要なモデルとプロバイダーをインポート
import 'package:smart_scheduling_platform/models/daily_availability_model.dart';
import 'package:smart_scheduling_platform/models/date_range_model.dart';
import 'package:smart_scheduling_platform/models/instructor_model.dart';
import 'package:smart_scheduling_platform/models/lesson_model.dart';
import 'package:smart_scheduling_platform/models/student_model.dart';
import 'package:smart_scheduling_platform/models/subject_model.dart';
import 'package:smart_scheduling_platform/models/timeslot_model.dart';
import 'package:smart_scheduling_platform/providers/timetable_provider.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';

class InstructorTimetableScreen extends ConsumerStatefulWidget {
  final Instructor instructor;
  const InstructorTimetableScreen({super.key, required this.instructor});

  @override
  ConsumerState<InstructorTimetableScreen> createState() =>
      _InstructorTimetableScreenState();
}

class _InstructorTimetableScreenState
    extends ConsumerState<InstructorTimetableScreen> {
  late DateTime _startOfWeek;

  @override
  void initState() {
    super.initState();
    _startOfWeek = _getStartOfWeek(DateTime.now());
  }

  DateTime _getStartOfWeek(DateTime date) {
    int daysToSubtract = date.weekday - 1;
    return DateTime(date.year, date.month, date.day - daysToSubtract, 0, 0);
  }

  void _goToPreviousWeek() {
    setState(() {
      _startOfWeek = _startOfWeek.subtract(const Duration(days: 7));
    });
  }

  void _goToNextWeek() {
    setState(() {
      _startOfWeek = _startOfWeek.add(const Duration(days: 7));
    });
  }

  Future<void> _assignLesson(
    Lesson droppedLesson,
    DateTime date,
    Timeslot timeslot,
  ) async {
    try {
      final timeParts = timeslot.startTime.split(':');
      final hour = int.tryParse(timeParts[0]) ?? 0;
      final minute = int.tryParse(timeParts[1]) ?? 0;
      final lessonDate = DateTime(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      );

      // 欠席授業からの振替作成
      if (droppedLesson.attendanceStatus == '欠席' ||
          droppedLesson.attendanceStatus == 'absent') {
        final batch = FirebaseFirestore.instance.batch();
        final originalLessonRef = FirebaseFirestore.instance
            .collection('lessons')
            .doc(droppedLesson.id);
        batch.update(originalLessonRef, {'attendanceStatus': '振替済'});

        final newLessonRef = FirebaseFirestore.instance
            .collection('lessons')
            .doc();
        batch.set(newLessonRef, {
          'studentId': droppedLesson.studentId,
          'subjectId': droppedLesson.subjectId,
          'instructorId': widget.instructor.id,
          'timeslotId': timeslot.id,
          'date': Timestamp.fromDate(lessonDate),
          'lessonType': '振替',
          'attendanceStatus': '未実施',
          'isOneOnOne': droppedLesson.isOneOnOne,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        await batch.commit();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('振替授業を作成しました。'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      // 未配置授業の配置 or 既存授業の移動
      else {
        await FirebaseFirestore.instance
            .collection('lessons')
            .doc(droppedLesson.id)
            .update({
              'instructorId': widget.instructor.id,
              'timeslotId': timeslot.id,
              'date': Timestamp.fromDate(lessonDate),
              'updatedAt': FieldValue.serverTimestamp(),
            });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('授業を配置/移動しました。'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('配置エラー: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final endOfWeek = _startOfWeek.add(const Duration(days: 7));
    final weekStr =
        '${DateFormat('y/MM/dd', 'ja_JP').format(_startOfWeek)} - ${DateFormat('MM/dd', 'ja_JP').format(endOfWeek.subtract(const Duration(days: 1)))}';
    final dateRange = DateRange(start: _startOfWeek, end: endOfWeek);

    // --- Providerの監視 ---
    final instructorLessonsAsync = ref.watch(
      lessonsForInstructorProvider((
        instructorId: widget.instructor.id,
        range: dateRange,
      )),
    );
    final instructorAvailabilitiesAsync = ref.watch(
      availabilitiesForUserProvider((
        userId: widget.instructor.id,
        range: dateRange,
      )),
    );
    final allLessonsAsync = ref.watch(allLessonsStreamProvider);

    final timeslotsAsync = ref.watch(timeslotsProvider);
    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);

    final unassignedLessons = ref.watch(unassignedLessonsProvider);
    final absentLessons = ref.watch(absentLessonsProvider);

    final isLoading =
        timeslotsAsync.isLoading ||
        studentsAsync.isLoading ||
        subjectsAsync.isLoading ||
        instructorLessonsAsync.isLoading ||
        instructorAvailabilitiesAsync.isLoading ||
        allLessonsAsync.isLoading;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.instructor.name}先生の時間割')),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加

      body: Column(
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
                  weekStr,
                  style: const TextStyle(
                    fontSize: 16,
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
          const Divider(),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 7,
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _buildTimetable(
                          instructorLessonsAsync.value ?? [],
                          // 週の範囲でフィルタリング
                          (allLessonsAsync.value ?? []).where((l) {
                            final lessonDate = l.date;
                            return lessonDate != null &&
                                lessonDate.isAfter(
                                  _startOfWeek.subtract(
                                    const Duration(seconds: 1),
                                  ),
                                ) &&
                                lessonDate.isBefore(endOfWeek);
                          }).toList(),
                          instructorAvailabilitiesAsync.value ?? [],
                          timeslotsAsync.value ?? [],
                          studentsAsync.value ?? [],
                          subjectsAsync.value ?? [],
                        ),
                ),
                Expanded(
                  flex: 3,
                  child: DefaultTabController(
                    length: 2,
                    child: Container(
                      color: Colors.grey[100],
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
                            child: Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: TabBarView(
                                children: [
                                  _buildTaskList(
                                    unassignedLessons,
                                    studentsAsync.value ?? [],
                                    subjectsAsync.value ?? [],
                                    isAbsentTab: false,
                                  ),
                                  _buildTaskList(
                                    absentLessons,
                                    studentsAsync.value ?? [],
                                    subjectsAsync.value ?? [],
                                    isAbsentTab: true,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskList(
    List<Lesson> lessons,
    List<Student> allStudents,
    List<Subject> allSubjects, {
    required bool isAbsentTab,
  }) {
    if (lessons.isEmpty) {
      return Center(
        child: Text(
          isAbsentTab ? '欠席授業はありません' : '未配置の授業はありません',
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }
    final studentMap = {for (var s in allStudents) s.id: s.name};
    final subjectMap = {for (var s in allSubjects) s.id: s.name};

    return ListView.builder(
      itemCount: lessons.length,
      itemBuilder: (context, index) {
        final lesson = lessons[index];
        final studentName = studentMap[lesson.studentId] ?? '不明';
        final subjectName = subjectMap[lesson.subjectId] ?? '不明';
        final displayText = '$studentName / $subjectName';

        return Draggable<Lesson>(
          data: lesson,
          feedback: Material(
            elevation: 4.0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.blueAccent,
              child: Text(
                displayText,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: 0.5,
            child: Card(child: ListTile(title: Text(displayText))),
          ),
          child: Card(
            color: isAbsentTab ? Colors.orange[50] : null,
            child: ListTile(
              title: Text(subjectName),
              subtitle: Text(studentName),
              leading: const Icon(Icons.drag_handle),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimetable(
    List<Lesson> instructorLessons,
    List<Lesson> allLessonsInWeek,
    List<DailyAvailability> instructorAvailabilities,
    List<Timeslot> timeslots,
    List<Student> students,
    List<Subject> subjects,
  ) {
    final studentMap = {for (var s in students) s.id: s.name};
    final subjectMap = {for (var s in subjects) s.id: s.name};

    final instructorLessonMap = groupBy(instructorLessons, (Lesson lesson) {
      if (lesson.date == null) return null;
      return '${lesson.date!.weekday - 1}_${lesson.timeslotId}';
    });
    instructorLessonMap.remove(null);

    final availabilityMap = {
      for (var avail in instructorAvailabilities)
        '${avail.date.weekday - 1}': avail.availableSlotIds,
    };
    final dayHeaders = ['月', '火', '水', '木', '金', '土', '日'];

    return SingleChildScrollView(
      child: Table(
        columnWidths: const {0: FixedColumnWidth(80.0)},
        border: TableBorder.all(color: Colors.grey.shade300),
        children: [
          TableRow(
            children: [
              Container(height: 40.0),
              ...dayHeaders.map(
                (h) => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Text(
                      h,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ],
          ),
          ...timeslots.map((timeslot) {
            return TableRow(
              children: [
                SizedBox(
                  height: 60,
                  child: Center(
                    child: Text(
                      timeslot.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                ...List.generate(7, (dayIndex) {
                  final key = '${dayIndex}_${timeslot.id}';
                  bool isDroppable = false;

                  return DragTarget<Lesson>(
                    builder: (context, candidateData, rejectedData) {
                      Color backgroundColor = Colors.white;
                      final draggedLesson = candidateData.firstOrNull;
                      final isAvailable = (availabilityMap['$dayIndex'] ?? [])
                          .contains(timeslot.id);

                      if (!isAvailable) {
                        backgroundColor = Colors.grey[200]!;
                        isDroppable = false;
                      } else if (draggedLesson != null) {
                        // 移動元と移動先が同じ場合は判定しない（自分自身との重複は許す）
                        bool isStudentFree = true;
                        if (draggedLesson.date != null &&
                            (draggedLesson.date!.weekday - 1 != dayIndex ||
                                draggedLesson.timeslotId != timeslot.id)) {
                          isStudentFree = !allLessonsInWeek.any(
                            (lesson) =>
                                lesson.studentId == draggedLesson.studentId &&
                                lesson.id != draggedLesson.id && // 自分自身はチェック対象外
                                lesson.date != null &&
                                lesson.date!.weekday == (dayIndex + 1) &&
                                lesson.timeslotId == timeslot.id,
                          );
                        }

                        if (isStudentFree) {
                          backgroundColor = Colors.green[100]!;
                          isDroppable = true;
                        } else {
                          backgroundColor = Colors.red[100]!;
                          isDroppable = false;
                        }
                      } else {
                        backgroundColor = Colors.white;
                        isDroppable = false;
                      }

                      final lessonsInCell = instructorLessonMap[key] ?? [];
                      return Container(
                        height: 60,
                        decoration: BoxDecoration(
                          color: backgroundColor,
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Stack(
                          children: [
                            if (candidateData.isNotEmpty && isDroppable)
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.blueAccent,
                                    width: 2,
                                  ),
                                ),
                              ),

                            Column(
                              children: lessonsInCell.take(2).map((lesson) {
                                return Expanded(
                                  child: Draggable<Lesson>(
                                    data: lesson,
                                    feedback: Material(
                                      child: SizedBox(
                                        width: 120,
                                        height: 28,
                                        child: _buildLessonCell(
                                          lesson,
                                          studentMap,
                                          subjectMap,
                                        ),
                                      ),
                                    ),
                                    childWhenDragging: const Opacity(
                                      opacity: 0.4,
                                    ),
                                    child: _buildLessonCell(
                                      lesson,
                                      studentMap,
                                      subjectMap,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    },
                    onWillAcceptWithDetails: (details) {
                      return isDroppable;
                    },
                    onAcceptWithDetails: (details) {
                      final newDate = _startOfWeek.add(
                        Duration(days: dayIndex),
                      );
                      _assignLesson(details.data, newDate, timeslot);
                    },
                  );
                }),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildLessonCell(
    Lesson lesson,
    Map<String, String> studentMap,
    Map<String, String> subjectMap,
  ) {
    Color backgroundColor;
    bool isStrikethrough = false;

    if (lesson.attendanceStatus == '欠席' ||
        lesson.attendanceStatus == 'absent') {
      backgroundColor = Colors.red[100]!;
      isStrikethrough = true;
    } else if (lesson.attendanceStatus == '振替済') {
      backgroundColor = Colors.grey[300]!;
      isStrikethrough = true;
    } else if (lesson.lessonType == '振替') {
      backgroundColor = Colors.orange[100]!;
    } else if (lesson.lessonType == '講習') {
      backgroundColor = Colors.cyan[100]!;
    } else {
      backgroundColor = Colors.green[200]!;
    }

    return Container(
      margin: const EdgeInsets.all(1),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Text(
          '${studentMap[lesson.studentId] ?? '不明'} / ${subjectMap[lesson.subjectId] ?? '不明'}',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            decoration: isStrikethrough ? TextDecoration.lineThrough : null,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
      ),
    );
  }
}
