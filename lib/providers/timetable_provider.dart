import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_scheduling_platform/models/student_model.dart';
import '../models/instructor_model.dart';
import '../models/lesson_model.dart';
import '../repositories/timetable_repository.dart';
import 'package:flutter/material.dart'; // DateTimeRangeのためにimport
import '../models/timeslot_model.dart';
// Availabilityモデルをインポート
import '../models/subject_model.dart';
import '../models/course_period_model.dart';
import '../models/daily_availability_model.dart';
import '../models/regular_lesson_rule_model.dart'; // 新しいモデルをインポート
import '../models/course_application_model.dart'; // 講習モデルをインポート
import '../models/school_model.dart';
import '../models/annual_calendar_pattern_model.dart';
import '../models/grade_model.dart'; // grade_modelをインポート
import 'package:smart_scheduling_platform/models/date_range_model.dart'; // ★ 新しく追加

/*
 * Riverpod Providers
 * Repositoryが取得したデータを、アプリの様々な場所（主にUI）に届ける役割（ウェイター）
 */

// アプリ全体でFirebaseFirestoreのインスタンスを共有するためのProvider
final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

// TimetableRepositoryをインスタンス化し、DI（依存性注入）するためのProvider
final timetableRepositoryProvider = Provider<TimetableRepository>((ref) {
  // firestoreProviderを監視し、Firestoreのインスタンスを受け取る
  return TimetableRepository(ref.watch(firestoreProvider));
});

// 全ての講師リストを提供するProvider
// FutureProviderは、非同期処理（Future）の結果を扱うのに便利
final instructorsProvider = FutureProvider<List<Instructor>>((ref) {
  // timetableRepositoryProviderを介してrepositoryのインスタンスを取得
  final repository = ref.watch(timetableRepositoryProvider);
  return repository.getInstructors();
});

// 全ての生徒リストを提供するProvider
final studentsProvider = FutureProvider<List<Student>>((ref) {
  final repository = ref.watch(timetableRepositoryProvider);
  return repository.getStudents();
});

// ★時間割の授業データを提供するProvider
// StreamProviderは、Stream（連続的なデータの流れ）を扱うのに便利
// .family修飾子を使うことで、Providerに外部からパラメータ（ここでは日付範囲）を渡せるようになる
final lessonsProvider = StreamProvider.family<List<Lesson>, DateTimeRange>((
  ref,
  dateRange,
) {
  final repository = ref.watch(timetableRepositoryProvider);
  // 渡された日付範囲で授業データを取得する
  return repository.getLessons(dateRange.start, dateRange.end);
});

// ... (既存のlessonsProviderなどのコードはそのまま) ...

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ ファイルの末尾に、以下のProviderを追加してください
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

// 【大元】全ての授業データをリアルタイムで監視する、たった一つのStream
final allLessonsStreamProvider = StreamProvider.autoDispose<List<Lesson>>((
  ref,
) {
  return ref
      .watch(firestoreProvider)
      .collection('lessons')
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
      );
});

// 【派生】大元のStreamを元に、「未配置」の授業リストをリアルタイムで作成
final unassignedLessonsProvider = Provider.autoDispose<List<Lesson>>((ref) {
  final lessonsAsync = ref.watch(allLessonsStreamProvider);
  return lessonsAsync.when(
    data: (lessons) {
      // 正しい定義でフィルタリング: 講師が未定で、生徒と科目が入っているもの
      return lessons.where((lesson) {
        return lesson.instructorId.isEmpty &&
            lesson.studentId.isNotEmpty &&
            lesson.subjectId.isNotEmpty;
      }).toList();
    },
    loading: () => [],
    error: (e, s) => [],
  );
});

// 【派生】大元のStreamを元に、「欠席」の授業リストをリアルタイムで作成
final absentLessonsProvider = Provider.autoDispose<List<Lesson>>((ref) {
  final lessonsAsync = ref.watch(allLessonsStreamProvider);
  return lessonsAsync.when(
    data: (lessons) {
      // 英語/日本語の揺れに対応したフィルタリング
      return lessons.where((lesson) {
        final status = lesson.attendanceStatus.toLowerCase();
        return status == '欠席' || status == 'absent';
      }).toList();
    },
    loading: () => [],
    error: (e, s) => [],
  );
});

// ... (既存のunassignedLessonsProviderなどのコードはそのまま) ...

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ ファイルの末尾に、以下のProviderを追加してください
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

// 全ての時間帯リストを提供するProvider
final timeslotsProvider = FutureProvider<List<Timeslot>>((ref) {
  final repository = ref.watch(timetableRepositoryProvider);
  return repository.getTimeslots();
});

// 全ての科目リストを提供するProvider
final subjectsProvider = FutureProvider<List<Subject>>((ref) {
  final repository = ref.watch(timetableRepositoryProvider);
  return repository.getSubjects();
});

// 全ての講習期間リストを提供するProvider
final coursePeriodsProvider = FutureProvider<List<CoursePeriod>>((ref) {
  final repository = ref.watch(timetableRepositoryProvider);
  return repository.getCoursePeriods();
});

// ユーザーID、期間名、対象月をまとめるためのクラス
class DailyAvailabilityQuery {
  final String userId;
  final String periodName;
  final DateTime month;

  DailyAvailabilityQuery({
    required this.userId,
    required this.periodName,
    required this.month,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyAvailabilityQuery &&
          runtimeType == other.runtimeType &&
          userId == other.userId &&
          periodName == other.periodName &&
          month == other.month;

  @override
  int get hashCode => userId.hashCode ^ periodName.hashCode ^ month.hashCode;
}

// 特定のユーザー、期間、月の「日ごとの可能時間」リストを取得するProvider
final dailyAvailabilitiesProvider =
    StreamProvider.family<List<DailyAvailability>, DailyAvailabilityQuery>((
      ref,
      query,
    ) {
      final repository = ref.watch(timetableRepositoryProvider);
      return repository.getDailyAvailabilitiesForMonth(
        userId: query.userId,
        periodName: query.periodName,
        month: query.month,
      );
    });
final regularLessonRulesProvider = StreamProvider<List<RegularLessonRule>>((
  ref,
) {
  final repository = ref.watch(timetableRepositoryProvider);
  return repository.getRegularLessonRules();
});

// 全ての講習申し込みを提供するProvider
final courseApplicationsProvider = StreamProvider<List<CourseApplication>>((
  ref,
) {
  // Repositoryにメソッドがなくても、ここで直接Firestoreを叩くことも可能
  return FirebaseFirestore.instance
      .collection('course_applications')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => CourseApplication.fromFirestore(doc))
            .toList(),
      );
});
// ★★★ 校舎リストを取得するProvider ★★★
final schoolsProvider = StreamProvider<List<School>>((ref) {
  return FirebaseFirestore.instance
      .collection('schools')
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => School.fromFirestore(doc)).toList(),
      );
});

// 全ての年間カレンダーパターンを提供するProvider
final annualCalendarPatternsProvider =
    FutureProvider<List<AnnualCalendarPattern>>((ref) {
      final repository = ref.watch(timetableRepositoryProvider);
      return repository.getAnnualCalendarPatterns();
    });
// ... (既存のProviderはそのまま) ...

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ ファイルの末尾に、以下のProviderを追加します
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

// ★★★ 学年リストを取得するProvider ★★★
final gradesProvider = StreamProvider<List<Grade>>((ref) {
  return FirebaseFirestore.instance
      .collection('grades')
      .orderBy('orderIndex') // orderIndexで並び替え
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => Grade.fromFirestore(doc)).toList(),
      );
});

// 【生徒別】特定の生徒の、全ての授業（配置済み・未配置・欠席など）を取得するProvider
final studentLessonsProvider = StreamProvider.family<List<Lesson>, String>((
  ref,
  studentId,
) {
  final allLessonsAsyncValue = ref.watch(allLessonsStreamProvider);
  return allLessonsAsyncValue.when(
    data: (lessons) => Stream.value(
      lessons.where((lesson) => lesson.studentId == studentId).toList(),
    ),
    loading: () => const Stream.empty(),
    error: (error, stack) => Stream.error(error, stack),
  );
});
// ... (既存のProviderはそのまま) ...

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ ファイルの末尾に、以下のProviderを追加します
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

// 特定の生徒の、指定された期間内の「配置済み」授業だけを取得するProvider
final weeklyLessonsProvider =
    StreamProvider.family<
      List<Lesson>,
      (String studentId, DateTimeRange dateRange)
    >((ref, params) {
      final studentId = params.$1;
      final dateRange = params.$2;

      final firestore = ref.watch(firestoreProvider);
      return firestore
          .collection('lessons')
          .where('studentId', isEqualTo: studentId)
          .where(
            'date',
            isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start),
          )
          .where(
            'date',
            isLessThan: Timestamp.fromDate(
              dateRange.end.add(const Duration(days: 1)),
            ),
          ) // endの日も含むように
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });
// ... (既存のProviderはそのまま) ...

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ ファイルの末尾に、以下のProviderを追加します
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

// 指定された期間内の全ての「配置済み」授業を取得するProvider
final allWeeklyLessonsProvider =
    StreamProvider.family<List<Lesson>, DateTimeRange>((ref, dateRange) {
      final firestore = ref.watch(firestoreProvider);
      return firestore
          .collection('lessons')
          .where(
            'date',
            isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start),
          )
          // endOfDayを表現するため、翌日の始まりより小さい、とするのが確実
          .where(
            'date',
            isLessThan: Timestamp.fromDate(
              dateRange.end.add(const Duration(days: 1)),
            ),
          )
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });
// ... (既存のProviderはそのまま) ...

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ ファイルの末尾に、以下のProviderを追加します
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★

// 指定された1日分の全ての「配置済み」授業を取得するProvider
final dailyLessonsProvider = StreamProvider.family<List<Lesson>, DateTime>((
  ref,
  date,
) {
  final firestore = ref.watch(firestoreProvider);
  final startOfDay = DateTime(date.year, date.month, date.day);
  final endOfDay = startOfDay.add(const Duration(days: 1));

  return firestore
      .collection('lessons')
      .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
      .where('date', isLessThan: Timestamp.fromDate(endOfDay))
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
      );
});

/// ★ Provider: 特定の生徒の、指定された期間内の授業リストを取得
final lessonsForStudentProvider = StreamProvider.autoDispose
    .family<List<Lesson>, ({String studentId, DateRange range})>((ref, params) {
      final startTimestamp = Timestamp.fromDate(params.range.start);
      final endTimestamp = Timestamp.fromDate(params.range.end);

      return FirebaseFirestore.instance
          .collection('lessons')
          .where('studentId', isEqualTo: params.studentId)
          .where('date', isGreaterThanOrEqualTo: startTimestamp)
          .where('date', isLessThan: endTimestamp)
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });

// lib/providers/timetable_provider.dart

// ... (ファイルの末尾に追記) ...

/// ★ Provider: 特定の生徒の「未配置」授業リストを取得
final unassignedLessonsForStudentProvider = StreamProvider.autoDispose
    .family<List<Lesson>, String>((ref, studentId) {
      return FirebaseFirestore.instance
          .collection('lessons')
          .where('studentId', isEqualTo: studentId)
          .where('instructorId', isEqualTo: '') // 講師が未定
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });
// lib/providers/timetable_provider.dart

// ... (ファイルの末尾に追記) ...

/// ★ Provider: 特定の講師の、指定された期間内の授業リストを取得
final lessonsForInstructorProvider = StreamProvider.autoDispose
    .family<List<Lesson>, ({String instructorId, DateRange range})>((
      ref,
      params,
    ) {
      // instructorIdが空の場合は空のリストを返す
      if (params.instructorId.isEmpty) {
        return Stream.value([]);
      }

      final startTimestamp = Timestamp.fromDate(params.range.start);
      final endTimestamp = Timestamp.fromDate(params.range.end);

      return FirebaseFirestore.instance
          .collection('lessons')
          .where('instructorId', isEqualTo: params.instructorId)
          .where('date', isGreaterThanOrEqualTo: startTimestamp)
          .where('date', isLessThan: endTimestamp)
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });

/// ★ Provider: 特定のユーザー(講師 or 生徒)の、指定された期間内の勤務/受講可能時間を取得
final availabilitiesForUserProvider = StreamProvider.autoDispose
    .family<List<DailyAvailability>, ({String userId, DateRange range})>((
      ref,
      params,
    ) {
      if (params.userId.isEmpty) {
        return Stream.value([]);
      }

      final startTimestamp = Timestamp.fromDate(params.range.start);
      final endTimestamp = Timestamp.fromDate(params.range.end);

      // 'daily_slots'サブコレクションに対して横断的にクエリを実行
      return FirebaseFirestore.instance
          .collectionGroup('daily_slots')
          .where('userId', isEqualTo: params.userId)
          .where('date', isGreaterThanOrEqualTo: startTimestamp)
          .where('date', isLessThan: endTimestamp)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => DailyAvailability.fromFirestore(doc))
                .toList(),
          );
    });
// lib/providers/timetable_provider.dart

// ... (ファイルの末尾に追記) ...

/// ★ Provider: 特定の生徒の「欠席」授業リストを取得
final absentLessonsForStudentProvider = StreamProvider.autoDispose
    .family<List<Lesson>, String>((ref, studentId) {
      return FirebaseFirestore.instance
          .collection('lessons')
          .where('studentId', isEqualTo: studentId)
          .where('attendanceStatus', isEqualTo: '欠席')
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
          );
    });

// lib/providers/timetable_provider.dart に追記

/// Provider: 指定された期間の「すべての」授業を取得する
final allLessonsProvider = StreamProvider.family<List<Lesson>, DateRange>((
  ref,
  range,
) {
  return FirebaseFirestore.instance
      .collection('lessons')
      .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(range.start))
      .where('date', isLessThan: Timestamp.fromDate(range.end))
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
      );
});
