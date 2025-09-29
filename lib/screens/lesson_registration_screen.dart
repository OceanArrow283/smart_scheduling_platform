// lib/screens/lesson_registration_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LessonRegistrationScreen extends StatefulWidget {
  const LessonRegistrationScreen({super.key});

  @override
  State<LessonRegistrationScreen> createState() =>
      _LessonRegistrationScreenState();
}

class _LessonRegistrationScreenState extends State<LessonRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedStudentId;
  String? _selectedInstructorId;
  String? _selectedSubject;
  int? _selectedPeriod;

  // Firestoreにデータを保存するロジック
  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      // 現在の日付を取得し、時間情報を0にリセット
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // lessonsコレクションに新しいドキュメントを追加
      await FirebaseFirestore.instance.collection('lessons').add({
        'studentId': _selectedStudentId,
        'instructorId': _selectedInstructorId,
        'subject': _selectedSubject,
        'date': Timestamp.fromDate(today), // 今日の日付を保存
        'period': _selectedPeriod,
        'status': '未実施',
      });

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('授業を保存しました')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('授業の登録')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // --- 生徒選択 ---
              FutureBuilder<QuerySnapshot>(
                future: FirebaseFirestore.instance.collection('students').get(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const SizedBox.shrink(); // データがなければ何も表示しない
                  }
                  final items = snapshot.data!.docs.map((doc) {
                    return DropdownMenuItem(
                      value: doc.id,
                      child: Text(
                        (doc.data() as Map<String, dynamic>)['name'] ?? '名前なし',
                      ),
                    );
                  }).toList();
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedStudentId,
                    hint: const Text('生徒を選択'),
                    items: items,
                    onChanged: (value) =>
                        setState(() => _selectedStudentId = value),
                    validator: (value) => value == null ? '生徒を選択してください' : null,
                    decoration: const InputDecoration(
                      labelText: '生徒',
                      border: OutlineInputBorder(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16.0),

              // --- 講師選択 ---
              FutureBuilder<QuerySnapshot>(
                future: FirebaseFirestore.instance
                    .collection('instructors')
                    .get(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox.shrink();
                  final items = snapshot.data!.docs.map((doc) {
                    return DropdownMenuItem(
                      value: doc.id,
                      child: Text(
                        (doc.data() as Map<String, dynamic>)['name'] ?? '名前なし',
                      ),
                    );
                  }).toList();
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedInstructorId,
                    hint: const Text('担当講師を選択'),
                    items: items,
                    onChanged: (value) =>
                        setState(() => _selectedInstructorId = value),
                    validator: (value) =>
                        value == null ? '担当講師を選択してください' : null,
                    decoration: const InputDecoration(
                      labelText: '担当講師',
                      border: OutlineInputBorder(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16.0),

              // --- 科目入力 ---
              // --- ▼▼▼ 科目選択をドロップダウンに変更 ▼▼▼ ---
              FutureBuilder<QuerySnapshot>(
                future: FirebaseFirestore.instance.collection('subjects').get(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox.shrink();
                  // ↓↓↓ mapの最後に <DropdownMenuItem<String>> を追加します ↓↓↓
                  final items = snapshot.data!.docs.map((doc) {
                    final subjectData = doc.data() as Map<String, dynamic>;
                    return DropdownMenuItem<String>(
                      value: subjectData['name'],
                      child: Text(subjectData['name'] ?? '名前なし'),
                    );
                  }).toList(); // ← ここは変更なし
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedSubject,
                    hint: const Text('科目を選択'),
                    items: items,
                    onChanged: (value) =>
                        setState(() => _selectedSubject = value),
                    validator: (value) => value == null ? '科目を選択してください' : null,
                    decoration: const InputDecoration(
                      labelText: '科目',
                      border: OutlineInputBorder(),
                    ),
                  );
                },
              ),

              // --- ▲▲▲ ここまで ▲▲▲ ---
              const SizedBox(height: 16.0),

              // --- コマ選択 ---
              DropdownButtonFormField<int>(
                initialValue: _selectedPeriod,
                hint: const Text('コマを選択'),
                items: [1, 2, 3, 4, 5].map((period) {
                  return DropdownMenuItem(
                    value: period,
                    child: Text('$period限'),
                  );
                }).toList(),
                onChanged: (value) => setState(() => _selectedPeriod = value),
                validator: (value) => value == null ? 'コマを選択してください' : null,
                decoration: const InputDecoration(
                  labelText: 'コマ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32.0),

              // --- 保存ボタン ---
              ElevatedButton(
                onPressed: _submitForm,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                ),
                child: const Text('保存する'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
