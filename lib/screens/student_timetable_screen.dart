// lib/screens/student_timetable_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:smart_scheduling_platform/models/date_range_model.dart';
import 'package:smart_scheduling_platform/models/daily_availability_model.dart';
import 'package:smart_scheduling_platform/models/instructor_model.dart';
import 'package:smart_scheduling_platform/models/lesson_model.dart';
import 'package:smart_scheduling_platform/models/subject_model.dart';
import 'package:smart_scheduling_platform/models/timeslot_model.dart';
import 'package:smart_scheduling_platform/models/student_model.dart';
import 'package:smart_scheduling_platform/providers/timetable_provider.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart'; // ★ 1. これを追加

/// Provider: 選択されている講師を管理する
final selectedInstructorProvider = StateProvider<Instructor?>((ref) => null);

class StudentTimetableScreen extends ConsumerStatefulWidget {
  final Student student;

  const StudentTimetableScreen({super.key, required this.student});

  @override
  ConsumerState<StudentTimetableScreen> createState() =>
      _StudentTimetableScreenState();
}

class _StudentTimetableScreenState
    extends ConsumerState<StudentTimetableScreen> {
  late DateTime _startOfWeek;

  @override
  void initState() {
    super.initState();
    _startOfWeek = _getStartOfWeek(DateTime.now());
  }

  // 月曜日を週の開始日として計算（時刻は00:00に）
  DateTime _getStartOfWeek(DateTime date) {
    int daysToSubtract = date.weekday - 1;
    final base = DateTime(date.year, date.month, date.day - daysToSubtract);
    return DateTime(base.year, base.month, base.day, 0, 0);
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

  // ★★★ ここから置き換え後の _assignLesson メソッド ★★★
  Future<void> _assignLesson(
    Lesson droppedLesson,
    Instructor instructor,
    DateTime date,
    Timeslot timeslot,
  ) async {
    try {
      // --- 時刻の組み立て ---
      final timeParts = timeslot.startTime.split(':');
      if (timeParts.length != 2)
        throw Exception("時刻形式が不正: ${timeslot.startTime}");
      final hour = int.tryParse(timeParts[0]) ?? 0;
      final minute = int.tryParse(timeParts[1]) ?? 0;
      final lessonDate = DateTime(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      );

      // --- ドロップされた授業の種類によって処理を分岐 ---

      //【ケースA】欠席授業からの振替作成
      // droppedLessonのattendanceStatusが'absent'ではなく'欠席'であるか確認
      if (droppedLesson.attendanceStatus == '欠席') {
        final batch = FirebaseFirestore.instance.batch();

        // 1. 元の欠席授業を「振替済」に更新
        final originalLessonRef = FirebaseFirestore.instance
            .collection('lessons')
            .doc(droppedLesson.id);
        batch.update(originalLessonRef, {'attendanceStatus': '振替済'});

        // 2. 新しい「振替授業」を作成
        final newLessonRef = FirebaseFirestore.instance
            .collection('lessons')
            .doc();
        batch.set(newLessonRef, {
          'studentId': droppedLesson.studentId,
          'subjectId': droppedLesson.subjectId,
          'instructorId': instructor.id,
          'timeslotId': timeslot.id,
          'date': Timestamp.fromDate(lessonDate),
          'lessonType': '振替', // 授業タイプを「振替」に
          'attendanceStatus': '未実施', // ステータスは「未実施」に
          'isOneOnOne': droppedLesson.isOneOnOne,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        await batch.commit(); // 2つの操作を同時に実行

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('振替授業を作成しました。'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
      //【ケースB】未配置授業の配置 (これまでのロジック)
      else {
        await FirebaseFirestore.instance
            .collection('lessons')
            .doc(droppedLesson.id)
            .update({
              'instructorId': instructor.id,
              'timeslotId': timeslot.id,
              'date': Timestamp.fromDate(lessonDate),
              'updatedAt': FieldValue.serverTimestamp(),
            });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('授業を配置しました。'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('配置エラー: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
  // ★★★ ここまで置き換え後の _assignLesson メソッド ★★★

  @override
  Widget build(BuildContext context) {
    final endOfWeek = _startOfWeek.add(const Duration(days: 7));
    final weekStr =
        '${DateFormat('y/MM/dd', 'ja_JP').format(_startOfWeek)} - ${DateFormat('MM/dd', 'ja_JP').format(endOfWeek.subtract(const Duration(days: 1)))}';
    final dateRange = DateRange(start: _startOfWeek, end: endOfWeek);

    // --- Provider の監視 ---
    final selectedInstructor = ref.watch(selectedInstructorProvider);
    final studentLessonsAsync = ref.watch(
      lessonsForStudentProvider((
        studentId: widget.student.id,
        range: dateRange,
      )),
    );
    final instructorLessonsAsync = ref.watch(
      lessonsForInstructorProvider((
        instructorId: selectedInstructor?.id ?? '',
        range: dateRange,
      )),
    );
    final instructorAvailabilitiesAsync = ref.watch(
      availabilitiesForUserProvider((
        userId: selectedInstructor?.id ?? '',
        range: dateRange,
      )),
    );
    final timeslotsAsync = ref.watch(timeslotsProvider);
    final instructorsAsync = ref.watch(instructorsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);
    final unassignedLessonsAsync = ref.watch(
      unassignedLessonsForStudentProvider(widget.student.id),
    );
    // [追加] 欠席授業を取得
    final absentLessonsAsync = ref.watch(
      absentLessonsForStudentProvider(widget.student.id),
    );

    final isLoading =
        timeslotsAsync.isLoading ||
        instructorsAsync.isLoading ||
        subjectsAsync.isLoading ||
        studentLessonsAsync.isLoading;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.student.name}さんの時間割')),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加
      body: Column(
        children: [
          // 週ナビゲーション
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
          // メインコンテンツ
          Expanded(
            child: Row(
              children: [
                // 中央：時間割表
                Expanded(
                  flex: 7,
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _buildTimetable(
                          studentLessonsAsync.value ?? [],
                          instructorLessonsAsync.value ?? [],
                          instructorAvailabilitiesAsync.value ?? [],
                          timeslotsAsync.value ?? [],
                          instructorsAsync.value ?? [],
                          subjectsAsync.value ?? [],
                        ),
                ),
                // 右側：アシストパネルとタスクパネル（タブ化）
                Expanded(
                  flex: 3,
                  child: DefaultTabController(
                    length: 2, // タブの数
                    child: Container(
                      color: Colors.grey[100],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- 配置アシストパネル ---
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '【配置アシスト】',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                instructorsAsync.when(
                                  data: (instructors) =>
                                      _buildInstructorDropdown(instructors),
                                  loading: () => const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                  error: (e, s) => const Text('講師の読込エラー'),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),

                          // --- タスクパネル (タブ) ---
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
                                  // 「未配置」タブの中身
                                  unassignedLessonsAsync.when(
                                    data: (lessons) => _buildTaskList(
                                      lessons,
                                      subjectsAsync.value ?? [],
                                      isAbsentTab: false,
                                    ),
                                    loading: () => const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                    error: (e, s) => const Text('読込エラー'),
                                  ),
                                  // 「欠席」タブの中身
                                  absentLessonsAsync.when(
                                    data: (lessons) => _buildTaskList(
                                      lessons,
                                      subjectsAsync.value ?? [],
                                      isAbsentTab: true,
                                    ),
                                    loading: () => const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                    error: (e, s) => const Text('読込エラー'),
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

  /// 講師選択のプルダウン
  Widget _buildInstructorDropdown(List<Instructor> instructors) {
    final selectedInstructor = ref.watch(selectedInstructorProvider);
    return DropdownButton<Instructor>(
      value: selectedInstructor,
      isExpanded: true,
      hint: const Text('担当講師を選択...'),
      items: instructors.map((instructor) {
        return DropdownMenuItem(
          value: instructor,
          child: Text(instructor.name),
        );
      }).toList(),
      onChanged: (instructor) {
        ref.read(selectedInstructorProvider.notifier).state = instructor;
      },
    );
  }

  /// 未配置 or 欠席授業リスト (Draggable対応)
  Widget _buildTaskList(
    List<Lesson> lessons,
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
    final subjectMap = {for (var s in allSubjects) s.id: s.name};
    return ListView.builder(
      itemCount: lessons.length,
      itemBuilder: (context, index) {
        final lesson = lessons[index];
        final subjectName = subjectMap[lesson.subjectId] ?? '不明';

        return Draggable<Lesson>(
          data: lesson,
          feedback: Material(
            elevation: 4.0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.blueAccent,
              child: Text(
                subjectName,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: 0.5,
            child: Card(child: ListTile(title: Text("..."))),
          ),
          child: Card(
            // 欠席タブの場合はカードを少し色付け
            color: isAbsentTab ? Colors.orange[50] : null,
            child: ListTile(
              title: Text(subjectName),
              // 欠席タブの場合は元の日付を表示
              subtitle: isAbsentTab && lesson.date != null
                  ? Text('元の日付: ${DateFormat('MM/dd').format(lesson.date!)}')
                  : null,
              leading: const Icon(Icons.drag_handle),
            ),
          ),
        );
      },
    );
  }

  /// 時間割表
  Widget _buildTimetable(
    List<Lesson> studentLessons,
    List<Lesson> instructorLessons,
    List<DailyAvailability> instructorAvailabilities,
    List<Timeslot> timeslots,
    List<Instructor> instructors,
    List<Subject> subjects,
  ) {
    final instructorMap = {for (var i in instructors) i.id: i.name};
    final subjectMap = {for (var s in subjects) s.id: s.name};
    final studentLessonMap = groupBy(
      studentLessons,
      (Lesson lesson) => '${lesson.date!.weekday - 1}_${lesson.timeslotId}',
    );
    final instructorLessonCountMap = instructorLessons.groupFoldBy<String, int>(
      (lesson) => '${lesson.date!.weekday - 1}_${lesson.timeslotId}',
      (p, e) => (p ?? 0) + 1,
    );
    final availabilityMap = {
      for (var avail in instructorAvailabilities)
        '${avail.date.weekday - 1}': avail.availableSlotIds,
    };
    final dayHeaders = ['月', '火', '水', '木', '金', '土', '日'];

    return SingleChildScrollView(
      child: Table(
        columnWidths: const {
          0: FixedColumnWidth(80.0), // timeslotColumnWidth
        },
        border: TableBorder.all(color: Colors.grey.shade300),
        children: [
          // ヘッダー行
          TableRow(
            children: [
              Container(height: 40),
              ...dayHeaders
                  .map(
                    (h) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          h,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ],
          ),
          // データ行
          ...timeslots.map((timeslot) {
            return TableRow(
              children: [
                SizedBox(
                  height: 60,
                  child: Center(
                    child: Text(
                      timeslot.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                ...List.generate(7, (dayIndex) {
                  final day = _startOfWeek.add(Duration(days: dayIndex));
                  final studentLesson =
                      studentLessonMap['${dayIndex}_${timeslot.id}']
                          ?.firstOrNull;
                  final selectedInstructor = ref.watch(
                    selectedInstructorProvider,
                  );

                  // --- 背景色とドロップ可否の判定ロジック ---
                  Color backgroundColor = Colors.white;
                  bool canDrop = false;

                  if (selectedInstructor != null) {
                    final lessonCount =
                        instructorLessonCountMap['${dayIndex}_${timeslot.id}'] ??
                        0;
                    final isAvailable = (availabilityMap['$dayIndex'] ?? [])
                        .contains(timeslot.id);

                    if (!isAvailable) {
                      backgroundColor = Colors.grey[200]!; // 勤務不可
                    } else if (studentLesson != null &&
                        studentLesson.instructorId == selectedInstructor.id) {
                      // 既にその講師の授業が自分自身の場合
                      backgroundColor = Colors.yellow[100]!; // 1名指導中として表示
                    } else if (lessonCount >= 2) {
                      backgroundColor = Colors.red[100]!; // 満席
                    } else if (lessonCount == 1) {
                      backgroundColor = Colors.yellow[100]!; // 1名指導中
                      canDrop = true;
                    } else {
                      backgroundColor = Colors.green[100]!; // 配置可能
                      canDrop = true;
                    }
                  }

                  // --- セルの中身の構築 ---
                  return DragTarget<Lesson>(
                    builder: (context, candidateData, rejectedData) {
                      return Container(
                        height: 60,
                        decoration: BoxDecoration(
                          color: backgroundColor,
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        // Stackを使って、授業セル(Draggable)を背景の上に重ねる
                        child: Stack(
                          children: [
                            // ドラッグ中のフィードバック
                            if (candidateData.isNotEmpty && canDrop)
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.blueAccent,
                                    width: 2,
                                  ),
                                ),
                              ),

                            // 授業が既に存在する場合、Draggableなウィジェットとして表示
                            if (studentLesson != null)
                              Draggable<Lesson>(
                                data: studentLesson,
                                feedback: Material(
                                  child: SizedBox(
                                    width: 120, // ドラッグ中の見た目の幅
                                    height: 58,
                                    child: _buildLessonCell(
                                      studentLesson,
                                      subjectMap,
                                      instructorMap,
                                    ),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.4,
                                ), // ドラッグ中は半透明にする
                                child: _buildLessonCell(
                                  studentLesson,
                                  subjectMap,
                                  instructorMap,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                    onAccept: (droppedLesson) {
                      // 配置ロジック
                      final newDate = _startOfWeek.add(
                        Duration(days: dayIndex),
                      );

                      // ドロップ先が有効な講師で、かつドロップ可能な場所であること
                      if (selectedInstructor != null && canDrop) {
                        // 授業を移動する場合
                        _assignLesson(
                          droppedLesson,
                          selectedInstructor,
                          newDate,
                          timeslot,
                        );
                      }
                      // ここにエラー通知のスナックバーなどを追加しても良い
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

  // ★★★ ここから置き換え後の _buildLessonCell メソッド ★★★
  Widget _buildLessonCell(
    Lesson lesson,
    Map<String, String> subjectMap,
    Map<String, String> instructorMap,
  ) {
    // --- ▼▼▼ 色の決定ロジックを追加 ▼▼▼ ---
    Color backgroundColor;
    bool isStrikethrough = false;

    if (lesson.attendanceStatus == '欠席') {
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
      backgroundColor = Colors.blue[100]!; // 通常授業
    }
    // --- ▲▲▲ ここまで ▲▲▲ ---

    return Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: backgroundColor, // ★ 決定した色を適用
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            subjectMap[lesson.subjectId] ?? '不明',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 11,
              decoration: isStrikethrough
                  ? TextDecoration.lineThrough
                  : null, // ★ 取り消し線
            ),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            instructorMap[lesson.instructorId] ?? '未定',
            style: TextStyle(
              fontSize: 10,
              decoration: isStrikethrough
                  ? TextDecoration.lineThrough
                  : null, // ★ 取り消し線
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ★★★ ここまで置き換え後の _buildLessonCell メソッド ★★★
}
