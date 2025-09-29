// lib/screens/master_timetable_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_scheduling_platform/screens/add_lesson_screen.dart';

import '../models/lesson_model.dart';
import '../models/student_model.dart';
import '../models/subject_model.dart';
import '../models/instructor_model.dart';
import '../models/timeslot_model.dart';
import '../providers/timetable_provider.dart';
import 'package:smart_scheduling_platform/screens/lesson_detail_screen.dart';

/// ★ グローバルProvider: 日別の授業
final dailyLessonsProvider = StreamProvider.autoDispose
    .family<List<Lesson>, DateTime>((ref, date) {
      final startOfDay = DateTime(date.year, date.month, date.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      return FirebaseFirestore.instance
          .collection('lessons')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('date', isLessThan: Timestamp.fromDate(endOfDay))
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });

/// ★ グローバルProvider: 未配置授業（生徒＋科目必須、講師未定）
final unassignedLessonsProvider = StreamProvider.autoDispose<List<Lesson>>((
  ref,
) {
  return FirebaseFirestore.instance
      .collection('lessons')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => Lesson.fromFirestore(doc))
            .where((lesson) {
              final hasStudent = lesson.studentId.isNotEmpty;
              final hasSubject = lesson.subjectId.isNotEmpty;
              final unassignedInstructor = lesson.instructorId.isEmpty;
              return hasStudent && hasSubject && unassignedInstructor;
            })
            .toList(),
      );
});

/// ★ グローバルProvider: 欠席授業
/// Firestore に英語/日本語が混在している可能性に対応するため、
/// ここでは全件スナップショットを受け取ってクライアント側でフィルタしています。
final absentLessonsProvider = StreamProvider.autoDispose<List<Lesson>>((ref) {
  return FirebaseFirestore.instance.collection('lessons').snapshots().map((
    snapshot,
  ) {
    return snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).where((
      lesson,
    ) {
      // attendanceStatus が英語 'absent' や日本語 '欠席' など混在しているケースに対応
      final s = lesson.attendanceStatus;
      final lower = s.toLowerCase();
      return lower == 'absent' || s == '欠席';
    }).toList();
  });
});

class MasterTimetableScreen extends ConsumerStatefulWidget {
  const MasterTimetableScreen({super.key});

  @override
  ConsumerState<MasterTimetableScreen> createState() =>
      _MasterTimetableScreenState();
}

class _MasterTimetableScreenState extends ConsumerState<MasterTimetableScreen> {
  DateTime _focusedDate = DateTime.now();

  void _goToPreviousDay() {
    setState(() {
      _focusedDate = _focusedDate.subtract(const Duration(days: 1));
    });
  }

  void _goToNextDay() {
    setState(() {
      _focusedDate = _focusedDate.add(const Duration(days: 1));
    });
  }

  /// attendanceStatus の値を判定（英語／日本語の混在に対応）
  bool _isAbsentStatus(String? rawStatus) {
    if (rawStatus == null) return false;
    final lower = rawStatus.toLowerCase();
    return lower == 'absent' || rawStatus == '欠席';
  }

  /// 保存時にマスター側では日本語で統一して書き込む
  String _toMasterStatus(String incoming) {
    final lower = incoming.toLowerCase();
    switch (lower) {
      case 'absent':
        return '欠席';
      case 'present':
        return '出席';
      case 'not_started':
        return '未実施';
      case 'makeup':
        return '振替';
      case 'makeup_done':
        return '振替済';
      // 日本語表記ならそのまま返す
      case '未実施':
      case '出席':
      case '欠席':
      case '振替':
      case '振替済':
        return incoming;
      default:
        // 不明なものは '未実施' にフォールバック
        return incoming == '' ? '未実施' : incoming;
    }
  }

  /// 授業を欠席としてマークする（Master側は日本語に統一して保存）
  Future<void> _markLessonAsAbsent(Lesson lesson) async {
    final statusToSave = _toMasterStatus('absent'); // => '欠席'
    await FirebaseFirestore.instance
        .collection('lessons')
        .doc(lesson.id)
        .update({'attendanceStatus': statusToSave});
  }

  /// 授業の欠席状態を解除する（'未実施' に戻す）
  Future<void> _cancelAbsence(Lesson lesson) async {
    final statusToSave = _toMasterStatus('not_started'); // => '未実施'
    await FirebaseFirestore.instance
        .collection('lessons')
        .doc(lesson.id)
        .update({'attendanceStatus': statusToSave});
  }

  /// 授業を削除する
  Future<void> _deleteLesson(Lesson lesson) async {
    await FirebaseFirestore.instance
        .collection('lessons')
        .doc(lesson.id)
        .delete();
  }

  // ★ 追加: ドラッグ＆ドロップで授業を移動させるためのメソッド
  Future<void> _moveLesson(
    Lesson lesson,
    String newInstructorId,
    String newTimeslotId,
  ) async {
    // Firestoreのドキュメントを更新
    await FirebaseFirestore.instance
        .collection('lessons')
        .doc(lesson.id)
        .update({'instructorId': newInstructorId, 'timeslotId': newTimeslotId});
  }

  /// 振替授業を設定する画面に遷移する
  void _navigateToMakeupLesson(Lesson lesson) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AddLessonScreen(originalLesson: lesson),
      ),
    );
  }

  /// 授業セルをタップしたときのアクションダイアログを表示する
  // lib/screens/master_timetable_screen.dart の _MasterTimetableScreenState 内

  // ... (クラスの他の部分は省略) ...

  /// 授業セルをタップしたときのアクションダイアログを表示する
  void _showLessonActionDialog(Lesson lesson) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final isAbsent = _isAbsentStatus(lesson.attendanceStatus);

        // ★ 変更: 共通のメニュー項目をリストとして定義
        final List<Widget> commonOptions = [
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(context).pop();
              // ★ 追加: LessonDetailScreenへ遷移
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => LessonDetailScreen(lessonId: lesson.id),
                ),
              );
            },
            child: const Text('詳細・編集...'),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(context).pop();
              _showDeleteConfirmationDialog(lesson);
            },
            child: const Text('この授業を削除する', style: TextStyle(color: Colors.red)),
          ),
        ];

        if (isAbsent) {
          // 欠席授業の場合のメニュー
          return SimpleDialog(
            title: const Text('欠席授業の操作'),
            children: [
              SimpleDialogOption(
                onPressed: () {
                  Navigator.of(context).pop();
                  _navigateToMakeupLesson(lesson);
                },
                child: const Text('振替授業を設定する'),
              ),
              SimpleDialogOption(
                onPressed: () {
                  Navigator.of(context).pop();
                  _cancelAbsence(lesson);
                },
                child: const Text('欠席を取り消す'),
              ),
              ...commonOptions, // ★ 共通メニューを展開
            ],
          );
        } else {
          // 通常授業の場合のメニュー
          return SimpleDialog(
            title: const Text('授業の操作'),
            children: [
              SimpleDialogOption(
                onPressed: () {
                  Navigator.of(context).pop();
                  _markLessonAsAbsent(lesson);
                },
                child: const Text('この授業を欠席にする'),
              ),
              ...commonOptions, // ★ 共通メニューを展開
            ],
          );
        }
      },
    );
  }

  /// 削除の最終確認ダイアログ
  void _showDeleteConfirmationDialog(Lesson lesson) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('授業の削除'),
        content: const Text('本当にこの授業を削除しますか？この操作は元に戻せません。'),
        actions: [
          TextButton(
            child: const Text('キャンセル'),
            onPressed: () => Navigator.of(context).pop(),
          ),
          TextButton(
            child: const Text('削除', style: TextStyle(color: Colors.red)),
            onPressed: () {
              Navigator.of(context).pop();
              _deleteLesson(lesson);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('yyyy/MM/dd(E)', 'ja_JP').format(_focusedDate);

    final lessonsAsync = ref.watch(dailyLessonsProvider(_focusedDate));
    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);
    final instructorsAsync = ref.watch(instructorsProvider);
    final timeslotsAsync = ref.watch(timeslotsProvider);

    final isLoading =
        lessonsAsync.isLoading ||
        studentsAsync.isLoading ||
        subjectsAsync.isLoading ||
        instructorsAsync.isLoading ||
        timeslotsAsync.isLoading;

    final hasError =
        lessonsAsync.hasError ||
        studentsAsync.hasError ||
        subjectsAsync.hasError ||
        instructorsAsync.hasError ||
        timeslotsAsync.hasError;

    return Scaffold(
      appBar: AppBar(
        title: const Text('全体時間割（講師×時間帯・日別）'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _goToPreviousDay,
          ),
          Center(
            child: Text(
              dateStr,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _goToNextDay,
          ),
        ],
      ),
      body: Row(
        children: [
          Expanded(
            flex: 7,
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : hasError
                ? const Center(child: Text('データの読み込みに失敗しました'))
                : _buildTimetableTable(
                    // ★ 変更: DragTargetとDraggableを組み込んだメソッド呼び出し
                    instructorsAsync.value ?? [],
                    timeslotsAsync.value ?? [],
                    lessonsAsync.value ?? [],
                    studentsAsync.value ?? [],
                    subjectsAsync.value ?? [],
                  ),
          ),
          Expanded(flex: 3, child: _buildTaskPanel()),
        ],
      ),
    );
  }

  /// ★ 変更: Tableウィジェットで時間割グリッドを構築 (Drag & Drop対応)
  Widget _buildTimetableTable(
    List<Instructor> instructors,
    List<Timeslot> timeslots,
    List<Lesson> lessons,
    List<Student> students,
    List<Subject> subjects,
  ) {
    const double cellWidth = 150.0;
    const double cellHeight = 80.0;
    const double headerHeight = 50.0;
    const double instructorColumnWidth = 100.0;

    final studentMap = {for (var s in students) s.id: s.name};
    final subjectMap = {for (var s in subjects) s.id: s.name};

    final lessonMap = groupBy(
      lessons.where((l) => l.instructorId.isNotEmpty && l.timeslotId != null),
      (Lesson l) => '${l.instructorId}_${l.timeslotId}',
    );

    List<TableRow> tableRows = [];

    // ヘッダー行
    tableRows.add(
      TableRow(
        children: [
          Container(
            width: instructorColumnWidth,
            height: headerHeight,
            alignment: Alignment.center,
            color: Colors.grey[200],
            child: const Text(
              '講師',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ...timeslots.map(
            (ts) => Container(
              width: cellWidth,
              height: headerHeight,
              alignment: Alignment.center,
              color: Colors.grey[200],
              child: Text(
                ts.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );

    // 講師ごとの行
    for (final instructor in instructors) {
      tableRows.add(
        TableRow(
          children: [
            Container(
              width: instructorColumnWidth,
              height: cellHeight,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(4),
              child: Text(
                instructor.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...timeslots.map((ts) {
              final key = '${instructor.id}_${ts.id}';
              final lessonsInCell = lessonMap[key] ?? [];

              // ★ 追加: DragTargetで全てのセルをドロップ可能にする
              return DragTarget<Lesson>(
                builder: (context, candidateData, rejectedData) {
                  // candidateData: ドラッグ中のデータがこのターゲット上にある場合にデータが入る
                  final isTarget = candidateData.isNotEmpty;
                  return Container(
                    width: cellWidth,
                    height: cellHeight,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      // ★ 追加: ドラッグ中のコマが上にある場合、枠線の色を変えてフィードバック
                      color: isTarget ? Colors.lightBlue[50] : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: lessonsInCell.map((lesson) {
                        final studentName =
                            studentMap[lesson.studentId] ?? '不明';
                        final subjectName =
                            subjectMap[lesson.subjectId] ?? '不明';
                        final isAbsent = _isAbsentStatus(
                          lesson.attendanceStatus,
                        );
                        final lessonColor = isAbsent
                            ? Colors.red[100]
                            : Colors.blue[100];
                        final lessonTextStyle = TextStyle(
                          fontSize: 11,
                          decoration: isAbsent
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        );

                        // ★ 追加: 授業セルをDraggableでラップ
                        return Draggable<Lesson>(
                          // ★ data: ドラッグするデータを設定 (Lessonオブジェクトそのもの)
                          data: lesson,
                          // ★ feedback: ドラッグ中に表示されるウィジェット
                          feedback: Material(
                            elevation: 4.0,
                            child: Container(
                              width: cellWidth - 4, // paddingを考慮
                              height:
                                  cellHeight / lessonsInCell.length -
                                  2, // paddingを考慮
                              color: lessonColor,
                              padding: const EdgeInsets.all(2),
                              child: Center(
                                child: Text(
                                  '$studentName / $subjectName',
                                  textAlign: TextAlign.center,
                                  style: lessonTextStyle,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                          // ★ child: ドラッグされていない通常時に表示されるウィジェット
                          child: Expanded(
                            child: GestureDetector(
                              onTap: () => _showLessonActionDialog(lesson),
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 1),
                                padding: const EdgeInsets.all(2),
                                color: lessonColor,
                                child: Tooltip(
                                  message:
                                      '$studentName / $subjectName ${isAbsent ? "(欠席)" : ""}',
                                  child: Text(
                                    '$studentName / $subjectName',
                                    textAlign: TextAlign.center,
                                    style: lessonTextStyle,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                },
                // ★ onAccept: データがドロップされた時の処理
                onAccept: (acceptedLesson) {
                  // 同じ場所へのドロップは何もしない
                  if (acceptedLesson.instructorId != instructor.id ||
                      acceptedLesson.timeslotId != ts.id) {
                    _moveLesson(acceptedLesson, instructor.id, ts.id);
                  }
                },
              );
            }),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        columnWidths: {
          0: const FixedColumnWidth(instructorColumnWidth),
          for (int i = 0; i < timeslots.length; i++)
            (i + 1): const FixedColumnWidth(cellWidth),
        },
        border: TableBorder.all(color: Colors.grey),
        children: tableRows,
      ),
    );
  }

  /// 右側のタスクパネル
  Widget _buildTaskPanel() {
    final unassignedLessonsAsync = ref.watch(unassignedLessonsProvider);
    final absentLessonsAsync = ref.watch(absentLessonsProvider);

    final studentsAsync = ref.watch(studentsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);

    return Container(
      color: Colors.grey[100],
      child: DefaultTabController(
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
              child: (studentsAsync.isLoading || subjectsAsync.isLoading)
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        // 未配置
                        unassignedLessonsAsync.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (e, s) => const Center(child: Text('読込エラー')),
                          data: (lessons) => _buildTaskList(
                            lessons,
                            studentsAsync.value ?? [],
                            subjectsAsync.value ?? [],
                          ),
                        ),
                        // 欠席
                        absentLessonsAsync.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (e, s) => const Center(child: Text('読込エラー')),
                          data: (lessons) => _buildTaskList(
                            lessons,
                            studentsAsync.value ?? [],
                            subjectsAsync.value ?? [],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// タスクリストUI
  Widget _buildTaskList(
    List<Lesson> lessons,
    List<Student> allStudents,
    List<Subject> allSubjects,
  ) {
    if (lessons.isEmpty) {
      return const Center(
        child: Text('タスクはありません', style: TextStyle(color: Colors.grey)),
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

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: ListTile(
            title: Text('$studentName / $subjectName'),
            subtitle: lesson.date != null
                ? Text(
                    '元の日付: ${DateFormat('MM/dd').format(lesson.date!)}',
                    style: const TextStyle(color: Colors.red),
                  )
                : const Text('日時・講師 未定'),
            trailing: const Chip(
              label: Text('配置する', style: TextStyle(color: Colors.white)),
              backgroundColor: Color.fromARGB(255, 243, 177, 33),
            ),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => AddLessonScreen(originalLesson: lesson),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
