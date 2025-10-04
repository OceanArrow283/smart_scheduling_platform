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
import '../models/daily_availability_model.dart'; // ★ 追加: 日別可能時間モデル
import '../models/grade_model.dart';
import '../models/school_model.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart'; // ★ 1. これを追加

/// ★ グローバルProvider: 日別の授業
final dailyLessonsProvider = StreamProvider.autoDispose
    .family<List<Lesson>, DateTime>((ref, date) {
      final startOfDay = DateTime(date.year, date.month, date.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      return FirebaseFirestore.instance
          .collection('lessons')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('date', isLessThan: Timestamp.fromDate(endOfDay))
          // ★ Firestoreの制約上、'!='での絞り込みは一度データを取得してから行います
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => Lesson.fromFirestore(doc))
                // ★★★ ここで「振替済」の授業を除外 ★★★
                .where((lesson) => lesson.attendanceStatus != '振替済')
                .toList(),
          );
    });

// ★ 追加: 特定の日の「全員の」可能時間を一度に取得するProvider
final dailyAvailabilitiesForDateProvider = StreamProvider.autoDispose
    .family<List<DailyAvailability>, DateTime>((ref, date) {
      final startOfDay = DateTime(date.year, date.month, date.day);
      // 'daily_slots'コレクションを横断的に検索して、指定された日付のデータを全て取得します
      return FirebaseFirestore.instance
          .collectionGroup('daily_slots')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .orderBy('date')
          .orderBy('userId')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => DailyAvailability.fromFirestore(doc))
                .toList(),
          );
    });

class MasterTimetableScreen extends ConsumerStatefulWidget {
  const MasterTimetableScreen({super.key});

  @override
  ConsumerState<MasterTimetableScreen> createState() =>
      _MasterTimetableScreenState();
}

// ★ 追加: 配置可能かの状態を定義する
enum PlacementStatus {
  valid, // 配置可能
  instructorUnavailable, // 講師がNG
  studentUnavailable, // 生徒がNG
  sameCell, // 同じコマへの移動
  subjectMismatch, // 講師がその科目を指導できない
  capacityExceeded, // 2名を超えている
  studentConflict, // 生徒のダブルブッキング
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

  // ignore: unused_element
  Future<void> _assignUnassignedLesson(
    Lesson lesson,
    String newInstructorId,
    String newTimeslotId,
    DateTime date,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('lessons')
          .doc(lesson.id)
          .update({
            'instructorId': newInstructorId,
            'timeslotId': newTimeslotId,
            'date': Timestamp.fromDate(date), // 日付も更新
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('授業の配置中にエラーが発生しました: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

  // ★★★ ここから下をまるごとコピーして貼り付ける ★★★
  Widget _buildLessonCard(
    Lesson lesson,
    List<Student> allStudents,
    List<Subject> allSubjects,
    List<Grade> allGrades,
    List<School> allSchools,
  ) {
    // 関連データを検索
    final student = allStudents.firstWhere(
      (s) => s.id == lesson.studentId,
      orElse: () => Student(
        id: '',
        name: '不明',
        gradeId: '',
        schoolId: '',
        status: '',
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      ),
    );
    final subject = allSubjects.firstWhere(
      (s) => s.id == lesson.subjectId,
      orElse: () => Subject(id: '', name: '不明'),
    );
    final grade = allGrades.firstWhere(
      (g) => g.id == student.gradeId,
      orElse: () => Grade(id: '', name: '不明', orderIndex: 999),
    );
    final school = allSchools.firstWhere(
      (sc) => sc.id == student.schoolId,
      orElse: () => School(id: '', name: '不明', annualCalendarPatternId: ''),
    );

    // 授業タイプに応じた色を決定
    Color lessonTypeColor;
    switch (lesson.lessonType) {
      case '講習':
        lessonTypeColor = Colors.blue;
        break;
      case '振替':
        lessonTypeColor = Colors.orange;
        break;
      default:
        lessonTypeColor = Colors.transparent; // 通常授業は色なし
    }
    // 欠席ステータスかどうかを判定
    final isAbsent = _isAbsentStatus(lesson.attendanceStatus);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.all(1),
      clipBehavior: Clip.hardEdge,
      // ★ 欠席の場合は背景色を薄い赤に、そうでない場合はデフォルト(白)にする
      color: isAbsent ? Colors.red[100] : null,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: lessonTypeColor, width: 5)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // 1行目: 生徒名 (学年)
              Text(
                '${student.name} (${grade.name})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),

              // 2行目: 科目 [種類] <校舎>
              Text(
                '${subject.name}[${lesson.lessonType}] <${school.name}>',
                style: const TextStyle(fontSize: 11),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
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

  // ignore: unused_element
  PlacementStatus _checkPlacementValidity({
    required Lesson draggedLesson,
    required Instructor targetInstructor,
    required Timeslot targetTimeslot,
    // ユーザーIDをキーにした可能時間Mapを引数に取る
    required Map<String, List<String>> userAvailabilityMap,
    required List<Lesson> allLessons, // ★ 追加: 全授業リストを引数に
  }) {
    // 同じ場所へのドロップは有効とする
    if (draggedLesson.instructorId == targetInstructor.id &&
        draggedLesson.timeslotId == targetTimeslot.id) {
      return PlacementStatus.sameCell;
    }

    // ルール①: 講師の勤務可能時間をチェック
    final instructorSlots = userAvailabilityMap[targetInstructor.id] ?? [];
    if (!instructorSlots.contains(targetTimeslot.id)) {
      return PlacementStatus.instructorUnavailable;
    }

    // ルール①: 生徒の受講可能時間をチェック
    final studentSlots = userAvailabilityMap[draggedLesson.studentId] ?? [];
    if (!studentSlots.contains(targetTimeslot.id)) {
      return PlacementStatus.studentUnavailable;
    }
    // ルール②: 講師の指導可能科目をチェック
    if (!targetInstructor.teachableSubjectIds.contains(
      draggedLesson.subjectId,
    )) {
      return PlacementStatus.subjectMismatch;
    }
    // 移動先のコマに既に存在する授業をリストアップ
    final lessonsInTargetCell = allLessons
        .where(
          (l) =>
              l.instructorId == targetInstructor.id &&
              l.timeslotId == targetTimeslot.id,
        )
        .toList();
    // ルール③: 2名を超えていないか (1対2指導の担保)
    if (lessonsInTargetCell.length >= 2) {
      return PlacementStatus.capacityExceeded;
    }
    // ルール④: 生徒が同じ時間帯に他の授業を持っていないか (ダブルブッキング防止)
    final studentHasConflict = allLessons.any(
      (l) =>
          l.studentId == draggedLesson.studentId &&
          l.timeslotId == targetTimeslot.id &&
          // 自分自身の移動元はチェック対象外にする
          l.id != draggedLesson.id,
    );
    if (studentHasConflict) {
      return PlacementStatus.studentConflict;
    }

    // 全てのチェックをクリア
    return PlacementStatus.valid;
  }

  // ★ 追加: 警告メッセージを表示するメソッド
  void _showWarningSnackBar(PlacementStatus status) {
    String message;
    switch (status) {
      case PlacementStatus.instructorUnavailable:
        message = 'エラー: 講師がこの時間に勤務できません。';
        break;
      case PlacementStatus.studentUnavailable:
        message = 'エラー: 生徒がこの時間に受講できません。';
        break;
      case PlacementStatus.subjectMismatch:
        message = 'エラー: 講師はこの科目を指導できません。';
        break;
      case PlacementStatus.capacityExceeded:
        message = 'エラー: このコマは既に満員です（2名まで）。';
        break;
      case PlacementStatus.studentConflict:
        message = 'エラー: この生徒は、既にこの時間に他の授業があります。';
        break;
      default:
        message = '不明なエラーにより配置できませんでした。';
    }

    // 画面下部にスナックバーでメッセージを表示
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(20),
        duration: const Duration(seconds: 3),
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
    final dailyAvailabilitiesAsync = ref.watch(
      dailyAvailabilitiesForDateProvider(_focusedDate),
    );
    final gradesAsync = ref.watch(gradesProvider); // ★ 追加
    final schoolsAsync = ref.watch(schoolsProvider); // ★ 追加

    final isLoading =
        lessonsAsync.isLoading ||
        studentsAsync.isLoading ||
        subjectsAsync.isLoading ||
        instructorsAsync.isLoading ||
        timeslotsAsync.isLoading ||
        dailyAvailabilitiesAsync.isLoading; // 追加
    gradesAsync.isLoading || // ★ 追加
        schoolsAsync.isLoading; // ★ 追加

    final hasError =
        lessonsAsync.hasError ||
        studentsAsync.hasError ||
        subjectsAsync.hasError ||
        instructorsAsync.hasError ||
        timeslotsAsync.hasError;
    dailyAvailabilitiesAsync.hasError; // 追加
    gradesAsync.hasError || // ★ 追加
        schoolsAsync.hasError; // ★ 追加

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
      drawer: const ShortcutDrawer(), // ★ 2. これを追加
      body: Row(
        children: [
          Expanded(
            flex: 12,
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
                    dailyAvailabilitiesAsync.value ?? [], // 追加
                    gradesAsync.value ?? [], // ★ 追加
                    schoolsAsync.value ?? [], // ★ 追加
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
    List<DailyAvailability> dailyAvailabilities, // ★ 引数に追加
    List<Grade> grades, // ★ 追加
    List<School> schools, // ★ 追加
  ) {
    const double cellWidth = 180.0;
    const double cellHeight = 95.0;
    const double headerHeight = 50.0;
    const double instructorColumnWidth = 100.0;

    final studentMap = {for (var s in students) s.id: s.name};
    final subjectMap = {for (var s in subjects) s.id: s.name};

    final lessonMap = groupBy(
      lessons.where((l) => l.instructorId.isNotEmpty && l.timeslotId != null),
      (Lesson l) => '${l.instructorId}_${l.timeslotId}',
    );

    // ★ 変更: 講師だけでなく「全ユーザー」の可能時間Mapを作成
    final userAvailabilityMap = {
      for (var avail in dailyAvailabilities)
        avail.userId: avail.availableSlotIds,
    };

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
              final availableSlots = userAvailabilityMap[instructor.id] ?? [];
              final isInstructorAvailable = availableSlots.contains(ts.id);

              // ★ 追加: DragTargetで全てのセルをドロップ可能にする
              return DragTarget<Lesson>(
                builder: (context, candidateData, rejectedData) {
                  // ★ ここからロジックを変更
                  Color backgroundColor = isInstructorAvailable
                      ? const Color.fromARGB(255, 242, 211, 150)
                      : Colors.white;

                  // もし授業がドラッグされていたら、配置可能かチェック
                  if (candidateData.isNotEmpty) {
                    final draggedLesson = candidateData.first!;
                    final status = _checkPlacementValidity(
                      draggedLesson: draggedLesson,
                      targetInstructor: instructor,
                      targetTimeslot: ts,
                      userAvailabilityMap: userAvailabilityMap,
                      allLessons: lessons, // ★ 追加
                    );

                    // 判定結果に応じて色を決定
                    switch (status) {
                      case PlacementStatus.valid:
                      case PlacementStatus.sameCell:
                        backgroundColor = Colors.green[100]!; // 配置可能
                        break;
                      default:
                        backgroundColor = Colors.red[100]!; // 配置不可
                    }
                  }

                  return Container(
                    width: cellWidth,
                    height: cellHeight,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      color: backgroundColor, // ★ 判定結果の色を適用
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      // ★★★ ここから下が、唯一の変更点です ★★★
                      children: lessonsInCell.map((lesson) {
                        return Draggable<Lesson>(
                          data: lesson,
                          feedback: Material(
                            elevation: 4.0,
                            child: Container(
                              width: cellWidth - 4,
                              height:
                                  cellHeight /
                                      (lessonsInCell.length > 1 ? 2 : 1) -
                                  4,
                              alignment: Alignment.center,
                              child: _buildLessonCard(
                                lesson,
                                students,
                                subjects,
                                grades,
                                schools,
                              ),
                            ),
                          ),
                          childWhenDragging: Container(
                            // ドラッグ中は元の場所に空白を表示
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: Colors.black.withOpacity(0.1),
                            ),
                          ),
                          child: Expanded(
                            child: GestureDetector(
                              onTap: () => _showLessonActionDialog(lesson),
                              // ★ 古いText表示から、新しい授業カードに変更
                              child: _buildLessonCard(
                                lesson,
                                students,
                                subjects,
                                grades,
                                schools,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                      // ★★★ ここまで ★★★
                    ),
                  );
                },
                // ★ onAccept: データがドロップされた時の処理
                // ★★★ onAccept の処理を変更 ★★★
                onAccept: (acceptedLesson) {
                  // acceptedLesson は、配置済み授業か未配置授業のどちらか

                  // すでに配置されている授業を、別のコマに移動する場合
                  if (acceptedLesson.date != null) {
                    if (acceptedLesson.instructorId != instructor.id ||
                        acceptedLesson.timeslotId != ts.id) {
                      _moveLesson(acceptedLesson, instructor.id, ts.id);
                    }
                  }
                  // 未配置の授業を、新しくコマに配置する場合
                  else {
                    _assignUnassignedLesson(
                      acceptedLesson,
                      instructor.id,
                      ts.id,
                      _focusedDate, // 現在表示している日付
                    );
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
  /// 右側のタスクパネル
  Widget _buildTaskPanel() {
    // ★ 変更: 正しいProvider名を呼び出します (両方とも"Stream"が付きません)
    final unassignedLessons = ref.watch(unassignedLessonsProvider);
    final absentLessons = ref.watch(absentLessonsProvider);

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
                        // ★★★ 変更点 ★★★
                        // Providerから直接リストが渡されるため、.when() は不要です。
                        // これで「未定義」エラーが解消されます。
                        _buildTaskList(
                          unassignedLessons,
                          studentsAsync.value ?? [],
                          subjectsAsync.value ?? [],
                        ),

                        // ★ こちらはStreamProviderなので、.when() を継続して使用します
                        // 欠席タブ
                        _buildTaskList(
                          absentLessons,
                          studentsAsync.value ?? [],
                          subjectsAsync.value ?? [],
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

        // ★★★ Draggableでラップする ★★★
        return Draggable<Lesson>(
          data: lesson, // ドラッグするデータをLessonオブジェクトそのものにする
          feedback: Material(
            // ドラッグ中に表示されるウィジェット
            elevation: 4.0,
            child: Container(
              padding: const EdgeInsets.all(12),
              color: Colors.blueAccent,
              child: Text(
                '$studentName / $subjectName',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
          childWhenDragging: const SizedBox.shrink(), // ドラッグ中は元の場所に何も表示しない
          child: Card(
            // 通常時に表示されるウィジェット
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: ListTile(
              title: Text('$studentName / $subjectName'),
              subtitle: lesson.date != null
                  ? Text(
                      '元の日付: ${DateFormat('MM/dd').format(lesson.date!)}',
                      style: const TextStyle(color: Colors.red),
                    )
                  : const Text('日時・講師 未定'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) =>
                        AddLessonScreen(originalLesson: lesson),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
