// lib/screens/attendance_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime _selectedDate = DateTime.now();

  // --- ★ここからが追加・修正部分 ---

  // マスターデータを保持するためのMap
  Map<String, dynamic> _masterData = {};
  bool _isMasterLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMasterData();
  }

  // 最初に全てのマスターデータを読み込む関数
  Future<void> _loadMasterData() async {
    try {
      final results = await Future.wait([
        FirebaseFirestore.instance.collection('students').get(),
        FirebaseFirestore.instance.collection('instructors').get(),
        FirebaseFirestore.instance.collection('subjects').get(),
        FirebaseFirestore.instance
            .collection('timeslots')
            .orderBy('orderIndex')
            .get(),
      ]);

      _masterData = {
        'students': {for (var doc in results[0].docs) doc.id: doc.data()},
        'instructors': {for (var doc in results[1].docs) doc.id: doc.data()},
        'subjects': {for (var doc in results[2].docs) doc.id: doc.data()},
        'timeslots': {for (var doc in results[3].docs) doc.id: doc.data()},
      };
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('マスターデータの読込エラー: $e')));
      }
    } finally {
      if (mounted) setState(() => _isMasterLoading = false);
    }
  }

  // 出欠ステータスを更新する関数
  Future<void> _updateStatus(String lessonId, String newStatus) async {
    await FirebaseFirestore.instance.collection('lessons').doc(lessonId).update(
      {
        'attendanceStatus': newStatus, // ★フィールド名を 'attendanceStatus' に修正
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
    // FutureBuilderを再実行するためにsetStateを呼ぶ
    setState(() {});
  }

  // 指定された日付の授業データだけを取得する関数
  Future<List<DocumentSnapshot>> _fetchLessonsForDate(DateTime date) async {
    final startOfDay = Timestamp.fromDate(
      DateTime(date.year, date.month, date.day),
    );
    final endOfDay = Timestamp.fromDate(
      DateTime(date.year, date.month, date.day, 23, 59, 59),
    );

    final lessonsSnapshot = await FirebaseFirestore.instance
        .collection('lessons')
        .where('date', isGreaterThanOrEqualTo: startOfDay)
        .where('date', isLessThanOrEqualTo: endOfDay)
        .get();

    // アプリ側で時間帯の表示順に並び替える
    final lessons = lessonsSnapshot.docs;
    lessons.sort((a, b) {
      final timeslotAOrder =
          _masterData['timeslots']?[a['timeslotId']]?['orderIndex'] ?? 99;
      final timeslotBOrder =
          _masterData['timeslots']?[b['timeslotId']]?['orderIndex'] ?? 99;
      return timeslotAOrder.compareTo(timeslotBOrder);
    });

    return lessons;
  }

  // --- ★ここまでが追加・修正部分 ---

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('出欠登録')),
      body: _isMasterLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        DateFormat('yyyy年MM月dd日').format(_selectedDate),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      ElevatedButton(
                        onPressed: () => _selectDate(context),
                        child: const Text('日付を選択'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<DocumentSnapshot>>(
                    future: _fetchLessonsForDate(_selectedDate),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(child: Text('エラー: ${snapshot.error}'));
                      }
                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return const Center(child: Text('この日の授業はありません'));
                      }

                      final lessonDocs = snapshot.data!;

                      return ListView.builder(
                        itemCount: lessonDocs.length,
                        itemBuilder: (context, index) {
                          final lesson = lessonDocs[index];
                          final lessonData =
                              lesson.data() as Map<String, dynamic>;

                          // マスターデータのMapから名前を安全に取得
                          final studentName =
                              _masterData['students']?[lessonData['studentId']]?['name'] ??
                              '生徒不明';
                          final instructorName =
                              _masterData['instructors']?[lessonData['instructorId']]?['name'] ??
                              '講師不明';
                          final subjectName =
                              _masterData['subjects']?[lessonData['subjectId']]?['name'] ??
                              '科目不明';
                          final timeslotName =
                              _masterData['timeslots']?[lessonData['timeslotId']]?['name'] ??
                              '時間不明';
                          final status =
                              lessonData['attendanceStatus'] ?? '未実施';

                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$timeslotName - $subjectName',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text('生徒: $studentName'),
                                  Text('講師: $instructorName'),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '状態: $status',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      DropdownButton<String>(
                                        value: status,
                                        items: ['未実施', '出席', '欠席', '振替', '振替済']
                                            .map(
                                              (label) => DropdownMenuItem(
                                                value: label,
                                                child: Text(label),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (value) {
                                          if (value != null) {
                                            _updateStatus(lesson.id, value);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
