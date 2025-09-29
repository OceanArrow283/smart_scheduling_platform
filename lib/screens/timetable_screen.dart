import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/lesson_datasource.dart';
import '../models/instructor_model.dart';
import '../models/lesson_model.dart';
import '../models/student_model.dart';
import '../providers/timetable_provider.dart';
// ignore: unused_import
import 'lesson_detail_screen.dart';

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  final CalendarController _calendarController = CalendarController();
  late DateTimeRange _visibleDateRange;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 6));
    _visibleDateRange = DateTimeRange(start: startOfWeek, end: endOfWeek);
  }

  @override
  void dispose() {
    _calendarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final instructorsAsyncValue = ref.watch(instructorsProvider);
    final studentsAsyncValue = ref.watch(studentsProvider);
    final lessonsAsyncValue = ref.watch(lessonsProvider(_visibleDateRange));

    return Scaffold(
      appBar: AppBar(
        title: const Text('週間時間割'),
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _calendarController.backward!(),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => _calendarController.forward!(),
          ),
        ],
      ),
      body: _buildBody(
        instructorsAsyncValue,
        studentsAsyncValue,
        lessonsAsyncValue,
      ),
    );
  }

  Widget _buildBody(
    AsyncValue<List<Instructor>> instructorsAsync,
    AsyncValue<List<Student>> studentsAsync,
    AsyncValue<List<Lesson>> lessonsAsync,
  ) {
    if (instructorsAsync.hasError ||
        studentsAsync.hasError ||
        lessonsAsync.hasError) {
      return const Center(child: Text('データ読み込み中にエラーが発生しました。'));
    }

    if (!instructorsAsync.hasValue ||
        !studentsAsync.hasValue ||
        !lessonsAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    // ignore: unnecessary_null_comparison
    final instructors = instructorsAsync.value!
        // ignore: unnecessary_null_comparison
        .where((i) => i != null)
        .toList();
    // ignore: unnecessary_null_comparison
    final students = studentsAsync.value!.where((s) => s != null).toList();
    final lessons = lessonsAsync.value!;

    if (instructors.isEmpty) {
      return const Center(child: Text('講師が登録されていません。'));
    }

    // 共通のリソース生成
    final calendarResources = instructors
        .map(
          (instructor) =>
              CalendarResource(displayName: instructor.name, id: instructor.id),
        )
        .toList();

    // 修正案① cascadeでresourcesを設定
    // ignore: unused_local_variable
    final dataSource1 = LessonDataSource(lessons, students)
      ..resources = calendarResources;

    // 修正案② LessonDataSourceのコンストラクタを拡張してresourcesを渡す（別ファイルを修正する必要あり）
    // final dataSource2 = LessonDataSource(
    //   lessons,
    //   students,
    //   resources: calendarResources,
    // );

    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
    // ★ 以下を return SfCalendar(...) のコードと差し替えてください
    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

    return SfCalendar(
      controller: _calendarController,
      view: CalendarView.timelineWeek,
      dataSource: LessonDataSource(lessons, students)
        ..resources = calendarResources,
      onViewChanged: (ViewChangedDetails details) {
        Future.microtask(() {
          setState(() {
            _visibleDateRange = DateTimeRange(
              start: details.visibleDates.first,
              end: details.visibleDates.last,
            );
          });
        });
      },
      appointmentBuilder: (context, details) {
        final lesson = details.appointments.first as Lesson;
        final studentName = (students.firstWhere(
          (s) => s.id == lesson.studentId,
          orElse: () => Student(
            id: '',
            name: '不明',
            status: '',
            schoolId: '',
            gradeId: '',
            createdAt: Timestamp.now(),
            updatedAt: Timestamp.now(),
          ),
        )).name;
        final subjectName = '数学'; // 仮
        final schoolName = 'OL個別'; // 仮
        final gradeName = '中3'; // 仮

        return Container(
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: Colors.blue[400],
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.blue[600]!, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  '$gradeName $studentName\n$subjectName ($schoolName)\n[${lesson.attendanceStatus}]',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
        // ★ GestureDetectorでタップを検知できるようにする
      },
      headerStyle: const CalendarHeaderStyle(
        textAlign: TextAlign.center,
        textStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      timeSlotViewSettings: const TimeSlotViewSettings(
        startHour: 14,
        endHour: 22,
        nonWorkingDays: <int>[DateTime.saturday, DateTime.sunday],
        timeIntervalHeight: 80,
      ),
      // resourceViewSettingsはdisplayNameTextStyleなどを設定する場所なので、このままでOK
      resourceViewSettings: const ResourceViewSettings(
        size: 150,
        displayNameTextStyle: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      // こちらが講師ラベルをデザインする正しいプロパティです
      resourceViewHeaderBuilder:
          (BuildContext context, ResourceViewHeaderDetails details) {
            // details.resource.idから講師IDを取得できます
            final instructorId = details.resource.id as String;
            final instructor = instructors.firstWhere(
              (inst) => inst.id == instructorId,
              orElse: () => Instructor(
                id: '',
                name: '不明',
                status: '',
                teachableSubjectIds: [],
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now(),
              ),
            );
            return Container(
              padding: const EdgeInsets.all(8.0),
              child: Text(instructor.name, textAlign: TextAlign.center),
            );
          },
    );
  }
}
