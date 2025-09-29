import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
// isSameDayはもう不要なので、table_calendarのインポートは削除できます

// プレビューされる授業データを保持するためのクラス
class LessonPreview {
  DateTime date;
  String studentId;
  String studentName;
  String subjectId;
  String instructorId;
  String timeslotId;
  String timeslotName;

  LessonPreview({
    required this.date,
    required this.studentId,
    required this.studentName,
    required this.subjectId,
    required this.instructorId,
    required this.timeslotId,
    required this.timeslotName,
  });
}

class RegularLessonScreen extends StatefulWidget {
  const RegularLessonScreen({super.key});

  @override
  State<RegularLessonScreen> createState() => _RegularLessonScreenState();
}

class _RegularLessonScreenState extends State<RegularLessonScreen> {
  final _formKey = GlobalKey<FormState>();

  // --- フォームの選択値 ---
  DocumentSnapshot? _selectedStudent;
  String? _selectedSubjectId;
  String? _selectedInstructorId;
  int? _selectedDayOfWeek;
  DocumentSnapshot? _selectedTimeslot;
  int _timesPerMonth = 4;
  DateTimeRange? _dateRange;

  // ★★★ 変更点①：新しい状態変数を追加 ★★★
  bool _isOneOnOne = true;
  final int _priority = 50; // 通常授業の優先度は中間

  // --- マスターデータとローディング状態 ---
  List<DocumentSnapshot> _students = [];
  List<DocumentSnapshot> _subjects = [];
  List<DocumentSnapshot> _instructors = [];
  List<DocumentSnapshot> _timeslots = [];
  bool _isMasterDataLoading = true;

  // --- プレビューリスト ---
  List<LessonPreview> _lessonPreviews = [];
  bool _isPreviewLoading = false;

  @override
  void initState() {
    super.initState();
    _loadMasterData();
  }

  Future<void> _loadMasterData() async {
    // このメソッドは変更ありません
    try {
      final results = await Future.wait([
        FirebaseFirestore.instance
            .collection('students')
            .where('status', isEqualTo: '受講中')
            .get(),
        FirebaseFirestore.instance
            .collection('subjects')
            .orderBy('createdAt')
            .get(),
        FirebaseFirestore.instance.collection('instructors').get(),
        FirebaseFirestore.instance
            .collection('timeslots')
            .orderBy('orderIndex')
            .get(),
      ]);
      if (mounted) {
        setState(() {
          _students = results[0].docs;
          _subjects = results[1].docs;
          _instructors = results[2].docs;
          _timeslots = results[3].docs;
          _isMasterDataLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('マスターデータの読込エラー: $e')));
        setState(() => _isMasterDataLoading = false);
      }
    }
  }

  Future<void> _generatePreview() async {
    // このメソッドは変更ありません
    if (!_formKey.currentState!.validate() || _dateRange == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('全ての項目を選択・入力してください')));
      return;
    }

    setState(() {
      _isPreviewLoading = true;
      _lessonPreviews.clear();
    });

    try {
      final studentData = _selectedStudent!.data() as Map<String, dynamic>;
      final schoolId = studentData['schoolId'];
      if (schoolId == null) throw Exception('生徒に校舎が設定されていません');

      final schoolDoc = await FirebaseFirestore.instance
          .collection('schools')
          .doc(schoolId)
          .get();
      if (!schoolDoc.exists) {
        throw Exception("schoolsコレクションにID '$schoolId' が見つかりません");
      }

      final patternId =
          (schoolDoc.data() as Map<String, dynamic>)['annualCalendarPatternId'];
      if (patternId == null) throw Exception('校舎にカレンダーパターンが設定されていません');

      final patternDoc = await FirebaseFirestore.instance
          .collection('annual_calendar_patterns')
          .doc(patternId)
          .get();
      if (!patternDoc.exists) {
        throw Exception(
          "annual_calendar_patternsコレクションにID '$patternId' が見つかりません",
        );
      }

      final lessonDaysData =
          (patternDoc.data() as Map<String, dynamic>)['lessonDays'] as List;
      final lessonDays = lessonDaysData.map((ts) {
        final date = (ts as Timestamp).toDate();
        return DateTime.utc(date.year, date.month, date.day);
      }).toSet();

      List<DateTime> potentialDates = [];
      final startDateUtc = DateTime.utc(
        _dateRange!.start.year,
        _dateRange!.start.month,
        _dateRange!.start.day,
      );
      final endDateUtc = DateTime.utc(
        _dateRange!.end.year,
        _dateRange!.end.month,
        _dateRange!.end.day,
      );

      for (
        var day = startDateUtc;
        day.isBefore(endDateUtc.add(const Duration(days: 1)));
        day = day.add(const Duration(days: 1))
      ) {
        if (day.weekday == _selectedDayOfWeek && lessonDays.contains(day)) {
          potentialDates.add(day);
        }
      }

      List<DateTime> finalDates = [];
      Map<String, List<DateTime>> monthlyGroups = {};
      for (var date in potentialDates) {
        final monthKey = DateFormat('yyyy-MM').format(date);
        monthlyGroups.putIfAbsent(monthKey, () => []).add(date);
      }
      monthlyGroups.forEach((month, dates) {
        dates.sort();
        finalDates.addAll(dates.take(_timesPerMonth));
      });

      _lessonPreviews = finalDates
          .map(
            (date) => LessonPreview(
              date: date,
              studentId: _selectedStudent!.id,
              studentName: (studentData)['name'],
              subjectId: _selectedSubjectId!,
              instructorId: _selectedInstructorId!,
              timeslotId: _selectedTimeslot!.id,
              timeslotName:
                  (_selectedTimeslot!.data() as Map<String, dynamic>)['name'],
            ),
          )
          .toList();

      if (_lessonPreviews.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('条件に一致する授業日が見つかりませんでした。カレンダーパターンや期間を確認してください。'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('プレビュー生成エラー: $e')));
      }
    } finally {
      setState(() => _isPreviewLoading = false);
    }
  }

  Future<void> _saveAllLessons() async {
    if (_lessonPreviews.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    final lessonsCollection = FirebaseFirestore.instance.collection('lessons');
    final historyCollection = FirebaseFirestore.instance.collection(
      'lesson_history',
    );

    for (var preview in _lessonPreviews) {
      final lessonRef = lessonsCollection.doc();
      // ★★★ 変更点②：保存するデータに新しい項目を追加 ★★★
      batch.set(lessonRef, {
        'studentId': preview.studentId,
        'subjectId': preview.subjectId,
        'instructorId': preview.instructorId,
        'timeslotId': preview.timeslotId,
        'date': Timestamp.fromDate(preview.date),
        'attendanceStatus': '未実施',
        'lessonType': '通常', // 授業種別を追加
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'isOneOnOne': _isOneOnOne, // ★追加
        'priority': _priority, // ★追加
      });
      batch.set(historyCollection.doc(), {
        'lessonId': lessonRef.id,
        'changedAt': FieldValue.serverTimestamp(),
        'changedBy': "（ログインユーザーID）", // TODO
        'changeDescription': '通常授業として新規作成されました。',
      });
    }

    try {
      await batch.commit();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_lessonPreviews.length}件の授業を登録しました')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存エラー: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('通常授業の一括設定')),
      body: _isMasterDataLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: Column(
                children: [
                  Expanded(
                    flex: 2,
                    child: ListView(
                      padding: const EdgeInsets.all(16.0),
                      children: [
                        DropdownButtonFormField<DocumentSnapshot>(
                          initialValue: _selectedStudent,
                          hint: const Text('生徒を選択'),
                          items: _students
                              .map((doc) {
                                final data =
                                    doc.data() as Map<String, dynamic>?;
                                if (data == null) return null;
                                return DropdownMenuItem(
                                  value: doc,
                                  child: Text(data['name'] ?? ''),
                                );
                              })
                              .whereType<DropdownMenuItem<DocumentSnapshot>>()
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _selectedStudent = value),
                          validator: (v) => v == null ? '生徒を選択してください' : null,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedSubjectId,
                          hint: const Text('科目を選択'),
                          items: _subjects
                              .map((doc) {
                                final data =
                                    doc.data() as Map<String, dynamic>?;
                                if (data == null) return null;
                                return DropdownMenuItem(
                                  value: doc.id,
                                  child: Text(data['name'] ?? ''),
                                );
                              })
                              .whereType<DropdownMenuItem<String>>()
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _selectedSubjectId = value),
                          validator: (v) => v == null ? '科目を選択してください' : null,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedInstructorId,
                          hint: const Text('担当講師を選択'),
                          items: _instructors
                              .map((doc) {
                                final data =
                                    doc.data() as Map<String, dynamic>?;
                                if (data == null) return null;
                                return DropdownMenuItem(
                                  value: doc.id,
                                  child: Text(data['name'] ?? ''),
                                );
                              })
                              .whereType<DropdownMenuItem<String>>()
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _selectedInstructorId = value),
                          validator: (v) => v == null ? '講師を選択してください' : null,
                        ),
                        const Divider(height: 16),
                        DropdownButtonFormField<int>(
                          initialValue: _selectedDayOfWeek,
                          hint: const Text('曜日を選択'),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('月曜日')),
                            DropdownMenuItem(value: 2, child: Text('火曜日')),
                            DropdownMenuItem(value: 3, child: Text('水曜日')),
                            DropdownMenuItem(value: 4, child: Text('木曜日')),
                            DropdownMenuItem(value: 5, child: Text('金曜日')),
                            DropdownMenuItem(value: 6, child: Text('土曜日')),
                            DropdownMenuItem(value: 7, child: Text('日曜日')),
                          ],
                          onChanged: (value) =>
                              setState(() => _selectedDayOfWeek = value),
                          validator: (v) => v == null ? '曜日を選択してください' : null,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<DocumentSnapshot>(
                          initialValue: _selectedTimeslot,
                          hint: const Text('時限を選択'),
                          items: _timeslots
                              .map((doc) {
                                final data =
                                    doc.data() as Map<String, dynamic>?;
                                if (data == null) return null;
                                return DropdownMenuItem(
                                  value: doc,
                                  child: Text(
                                    "${data['name']} (${data['startTime']} - ${data['endTime']})",
                                  ),
                                );
                              })
                              .whereType<DropdownMenuItem<DocumentSnapshot>>()
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _selectedTimeslot = value),
                          validator: (v) => v == null ? '時限を選択してください' : null,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<int>(
                          initialValue: _timesPerMonth,
                          items: [1, 2, 3, 4, 5]
                              .map(
                                (count) => DropdownMenuItem(
                                  value: count,
                                  child: Text('月 $count 回'),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _timesPerMonth = value!),
                        ),
                        const Divider(height: 16),
                        ListTile(
                          leading: const Icon(Icons.date_range),
                          title: const Text('適用期間'),
                          subtitle: Text(
                            _dateRange == null
                                ? 'タップして期間を選択'
                                : '${DateFormat('yyyy/MM/dd').format(_dateRange!.start)} - ${DateFormat('yyyy/MM/dd').format(_dateRange!.end)}',
                          ),
                          onTap: () async {
                            final picked = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime.now().subtract(
                                const Duration(days: 365),
                              ),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365 * 2),
                              ),
                            );
                            if (picked != null) {
                              setState(() => _dateRange = picked);
                            }
                          },
                        ),
                        const SizedBox(height: 16),

                        // ★★★ 変更点③：新しい設定項目用のUIを追加 ★★★
                        const Divider(height: 16),
                        const Text(
                          '授業形式・優先度',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        CheckboxListTile(
                          title: const Text('この授業は1対1ですか？'),
                          subtitle: const Text(
                            'オフにすると、自動配置の際に1対2の組み合わせ対象になります。',
                          ),
                          value: _isOneOnOne,
                          onChanged: (value) =>
                              setState(() => _isOneOnOne = value ?? true),
                        ),

                        // TODO: 優先度を設定するUI（例: Slider）を追加
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _generatePreview,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text('授業を生成プレビュー'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(thickness: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32.0,
                      vertical: 8.0,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '生成された授業: ${_lessonPreviews.length}件',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                  if (_isPreviewLoading)
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    Expanded(
                      flex: 1,
                      child: ListView.builder(
                        itemCount: _lessonPreviews.length,
                        itemBuilder: (context, index) {
                          final preview = _lessonPreviews[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 4.0,
                            ),
                            child: ListTile(
                              title: Text(
                                DateFormat(
                                  'yyyy年M月d日 (E)',
                                  'ja_JP',
                                ).format(preview.date),
                              ),
                              subtitle: Text(preview.timeslotName),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _lessonPreviews.removeAt(index);
                                  });
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  if (_lessonPreviews.isNotEmpty && !_isPreviewLoading)
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          minimumSize: const Size.fromHeight(50),
                        ),
                        onPressed: _saveAllLessons,
                        child: Text('${_lessonPreviews.length}件の授業を一括登録する'),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
