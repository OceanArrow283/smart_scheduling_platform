import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';
import '../models/lesson_model.dart';
import '../models/student_model.dart';

/*
 * LessonDataSource
 * FirestoreのデータとカレンダーUIの間の「通訳」を担当するクラス
 */
class LessonDataSource extends CalendarDataSource {
  // コンストラクタ
  LessonDataSource(List<Lesson> source, List<Student> students) {
    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
    // ★ ここが修正点 ①
    // ★ 日時(date)がnullの授業（未配置授業）は表示対象外なので、ここで除外します。
    appointments = source.where((lesson) => lesson.date != null).toList();
    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

    // 生徒のIDと名前を簡単に検索できるように、Mapに変換しておく
    _studentMap = {for (var student in students) student.id: student.name};
  }

  // 生徒のIDと名前の対応表
  late final Map<String, String> _studentMap;

  // appointment（=Lesson）から開始時刻を取得する
  @override
  DateTime getStartTime(int index) {
    final Lesson lesson = appointments![index];
    // この時点でlesson.dateはnullではないことが保証されている
    return lesson.date!;
  }

  // appointment（=Lesson）から終了時刻を取得する
  @override
  DateTime getEndTime(int index) {
    final Lesson lesson = appointments![index];
    // TODO: timeslotIdを使って終了時刻を計算する必要があります。
    //       一旦、仮で1時間後の時刻を返します。
    // この時点でlesson.dateはnullではないことが保証されている
    return lesson.date!.add(const Duration(hours: 1));
  }

  // ★appointment（=Lesson）をどのリソース（=講師）に紐付けるかを指定する
  @override
  // ignore: override_on_non_overriding_member
  Object? getResourceId(int index) {
    final Lesson lesson = appointments![index];
    // Lessonが持つinstructorIdを返すことで、カレンダーが正しい講師の行に表示してくれる
    return lesson.instructorId;
  }

  // appointment（=Lesson）の件名（タイトル）を取得する
  @override
  String getSubject(int index) {
    final Lesson lesson = appointments![index];
    // 生徒IDを使ってMapから生徒名を取得する
    final studentName = _studentMap[lesson.studentId] ?? '不明な生徒';

    // TODO: subjectIdを使って科目名を取得する必要があります。
    //       一旦、仮で生徒名と科目IDを表示します。
    return '$studentName (${lesson.subjectId})';
  }

  // appointment（=Lesson）の色を取得する
  @override
  Color getColor(int index) {
    // TODO: 出欠ステータスなどに応じて色分けを実装できます
    return Colors.blue;
  }

  // Lessonオブジェクトそのものを返す
  Lesson getLesson(int index) {
    return appointments![index] as Lesson;
  }
}
