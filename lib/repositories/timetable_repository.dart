import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/instructor_model.dart';
import '../models/lesson_model.dart';
import '../models/student_model.dart';
// 他のモデルも必要に応じてインポートしてください
import '../models/timeslot_model.dart';
// ... (import文にavailability_modelを追加)
import '../models/availability_model.dart';
import '../models/subject_model.dart';
import '../models/course_period_model.dart';
import '../models/daily_availability_model.dart'; // 新しいモデルをインポート
import 'package:intl/intl.dart';
import '../models/regular_lesson_rule_model.dart';
import '../models/course_application_model.dart';
import '../models/school_model.dart';
import '../models/annual_calendar_pattern_model.dart';

class TimetableRepository {
  final FirebaseFirestore _firestore;

  TimetableRepository(this._firestore);

  // 時間割に表示する「配置済みの授業」だけを取得する
  Stream<List<Lesson>> getLessons(DateTime startDate, DateTime endDate) {
    return _firestore
        .collection('lessons')
        // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
        // ★ ここが修正点です！
        // ★ 'date' フィールドが null のドキュメントは、この時点で除外します。
        .where('date', isNotEqualTo: null)
        // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList();
        });
  }

  // 全ての通常授業ルールを取得する
  Stream<List<RegularLessonRule>> getRegularLessonRules() {
    return _firestore
        .collection('regular_lesson_rules')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => RegularLessonRule.fromFirestore(doc))
              .toList(),
        );
  }

  Stream<List<Lesson>> getAbsentLessons() {
    return _firestore
        .collection('lessons')
        .where('attendanceStatus', isEqualTo: '欠席')
        .orderBy('date', descending: true) // 新しい欠席から順に表示
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Lesson.fromFirestore(doc)).toList(),
        );
  }

  // 全ての講師データをFirestoreから一度だけ取得する
  Future<List<Instructor>> getInstructors() async {
    final snapshot = await _firestore.collection('instructors').get();
    return snapshot.docs.map((doc) => Instructor.fromFirestore(doc)).toList();
  }

  // 全ての生徒データを取得する
  Future<List<Student>> getStudents() async {
    final snapshot = await _firestore.collection('students').get();
    return snapshot.docs.map((doc) => Student.fromFirestore(doc)).toList();
  }

  // 全ての時間帯データを取得する
  Future<List<Timeslot>> getTimeslots() async {
    final snapshot = await _firestore
        .collection('timeslots')
        .orderBy('orderIndex')
        .get();
    return snapshot.docs.map((doc) => Timeslot.fromFirestore(doc)).toList();
  }

  Future<Availability?> getAvailability(
    String userId,
    String periodName,
  ) async {
    final snapshot = await _firestore
        .collection('availabilities')
        .where('userId', isEqualTo: userId)
        .where('periodName', isEqualTo: periodName)
        .limit(1)
        .get();

    if (snapshot.docs.isNotEmpty) {
      return Availability.fromFirestore(snapshot.docs.first);
    }
    return null; // データがなければnullを返す
  }

  // 可能時間データを保存・更新する
  Future<void> setAvailability({
    required String userId,
    required String userType,
    required String periodName,
    required List<String> availableSlotIds,
  }) async {
    // 既存のデータがあるか確認
    final existing = await getAvailability(userId, periodName);

    final data = {
      'userId': userId,
      'userType': userType,
      'periodName': periodName,
      'availableSlotIds': availableSlotIds,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (existing != null) {
      // 既存データがあれば更新
      await _firestore
          .collection('availabilities')
          .doc(existing.id)
          .update(data);
    } else {
      // なければ新規作成
      await _firestore.collection('availabilities').add(data);
    }
  }

  Future<List<Subject>> getSubjects() async {
    final snapshot = await _firestore.collection('subjects').get();
    return snapshot.docs.map((doc) => Subject.fromFirestore(doc)).toList();
  }

  // 全ての講習期間データを取得する
  Future<List<CoursePeriod>> getCoursePeriods() async {
    final snapshot = await _firestore
        .collection('course_periods')
        .orderBy('startDate')
        .get();
    return snapshot.docs.map((doc) => CoursePeriod.fromFirestore(doc)).toList();
  }

  // まず、親となるAvailabilityドキュメントを取得または作成する
  Future<String> _getOrCreateAvailabilityDocId({
    required String userId,
    required String userType,
    required String periodName,
  }) async {
    final query = _firestore
        .collection('availabilities')
        .where('userId', isEqualTo: userId)
        .where('periodName', isEqualTo: periodName)
        .limit(1);

    final snapshot = await query.get();

    if (snapshot.docs.isNotEmpty) {
      // 既存のドキュメントがあれば、そのIDを返す
      return snapshot.docs.first.id;
    } else {
      // なければ、新しいドキュメントを作成して、そのIDを返す
      final newDocRef = await _firestore.collection('availabilities').add({
        'userId': userId,
        'userType': userType,
        'periodName': periodName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return newDocRef.id;
    }
  }

  // 指定された月の「日ごとの可能時間」データをまとめて取得する
  Stream<List<DailyAvailability>> getDailyAvailabilitiesForMonth({
    required String userId,
    required String periodName,
    required DateTime month,
  }) async* {
    final availabilityId = await _getOrCreateAvailabilityDocId(
      userId: userId,
      userType: '',
      periodName: periodName,
    );

    // 取得する月の初日と最終日を計算
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 0);

    // サブコレクションからデータを取得
    final stream = _firestore
        .collection('availabilities')
        .doc(availabilityId)
        .collection('daily_slots')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
        .snapshots();

    // StreamのデータをDailyAvailabilityのリストに変換して返す
    yield* stream.map(
      (snapshot) => snapshot.docs
          .map((doc) => DailyAvailability.fromFirestore(doc))
          .toList(),
    );
  }

  // 複数の日付の可能時間データを一括で保存（更新）する
  Future<void> saveDailyAvailabilities({
    required String userId,
    required String userType,
    required String periodName,
    // Key: 日付 (yyyy-MM-dd), Value: その日の可能コマIDリスト
    required Map<String, List<String>> dailySlotsMap,
  }) async {
    final availabilityId = await _getOrCreateAvailabilityDocId(
      userId: userId,
      userType: userType,
      periodName: periodName,
    );

    // バッチ書き込みを開始（複数の操作を一度にまとめて行うための安全な方法）
    final batch = _firestore.batch();
    final dailySlotsCollection = _firestore
        .collection('availabilities')
        .doc(availabilityId)
        .collection('daily_slots');

    // Mapの各エントリに対して、ドキュメントの作成または更新を行う
    for (var entry in dailySlotsMap.entries) {
      final dateString = entry.key; // "2025-08-01"
      final slotIds = entry.value;
      final date = DateFormat('yyyy-MM-dd').parse(dateString);

      final docRef = dailySlotsCollection.doc(dateString); // ドキュメントIDを日付にする
      batch.set(docRef, {
        'date': Timestamp.fromDate(date),
        'availableSlotIds': slotIds,
        'userId': userId, // ★ 追加: 誰のデータか分かるようにIDを保存
      });
    }

    // 期間内の他のデータを一度削除
    final existingDocs = await dailySlotsCollection.get();
    for (var doc in existingDocs.docs) {
      if (!dailySlotsMap.keys.contains(doc.id)) {
        batch.delete(doc.reference);
      }
    }

    // 最後に、親ドキュメントの更新日時も記録
    batch.update(_firestore.collection('availabilities').doc(availabilityId), {
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // まとめた操作を一度に実行
    await batch.commit();
  }

  Future<void> createLessonsFromApplication(
    CourseApplication application,
  ) async {
    // バッチ書き込みを開始（複数の操作を一度にまとめて行うための安全な方法）
    final batch = _firestore.batch();
    final lessonsCollection = _firestore.collection('lessons');

    // 申し込みに含まれる各科目と回数のペアに対してループ処理
    for (final subjectCount in application.subjects) {
      // 指定された回数だけ、未配置の授業データを作成
      for (int i = 0; i < subjectCount.count; i++) {
        final newLessonRef = lessonsCollection.doc(); // 新しいドキュメントIDを自動生成

        batch.set(newLessonRef, {
          'studentId': application.studentId,
          'subjectId': subjectCount.subjectId,
          'lessonType': '講習', // 授業種別を'講習'に設定
          'attendanceStatus': '未実施',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          // date, timeslotId, instructorId は未定なので、フィールド自体を作成しない (またはnullを設定)
          'date': null,
          'timeslotId': null,
          'instructorId': null,
          // TODO: 生徒情報からschoolIdやgradeIdを引っ張ってきて設定すると、よりリッチなデータになる
          'schoolId': null,
          'isOneOnOne': application.isOneOnOneHope,
          'priority': application.priority,
        });
      }
    }

    // まとめた操作を一度に実行
    await batch.commit();
  }

  Future<void> createLessonsFromRule(
    RegularLessonRule rule,
    List<DateTime> lessonDates,
  ) async {
    final batch = _firestore.batch();
    final lessonsCollection = _firestore.collection('lessons');

    // 計算された各授業日に対して、授業データを作成
    for (final date in lessonDates) {
      final newLessonRef = lessonsCollection.doc();

      // timeslotIdから開始時刻を解決する必要があるが、一旦リポジトリでは日付のみを扱う
      // 時間の結合はUI側で行うか、Cloud Functionsで行うのが望ましい
      // ここでは、日付のみをTimestampとして保存する

      batch.set(newLessonRef, {
        'studentId': rule.studentId,
        'subjectId': rule.subjectId,
        'instructorId': rule.instructorId,
        'timeslotId': rule.timeslotId,
        'date': Timestamp.fromDate(date), // 計算された日付を設定
        'lessonType': '通常',
        'attendanceStatus': '未実施',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        // TODO: 生徒情報からschoolIdやgradeIdを設定
        'schoolId': null,
      });
    }

    await batch.commit();
  }

  Future<List<School>> getSchools() async {
    final snapshot = await _firestore.collection('schools').get();
    return snapshot.docs.map((doc) => School.fromFirestore(doc)).toList();
  }

  // 全ての年間カレンダーパターンを取得する
  Future<List<AnnualCalendarPattern>> getAnnualCalendarPatterns() async {
    final snapshot = await _firestore
        .collection('annual_calendar_patterns')
        .get();
    return snapshot.docs
        .map((doc) => AnnualCalendarPattern.fromFirestore(doc))
        .toList();
  }
}
