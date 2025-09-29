// lib/widgets/lesson_dialog.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LessonDialog extends StatefulWidget {
  final DateTime initialDate;
  final String instructorId;

  const LessonDialog({
    super.key,
    required this.initialDate,
    required this.instructorId,
  });

  @override
  State<LessonDialog> createState() => _LessonDialogState();
}

class _LessonDialogState extends State<LessonDialog> {
  String? _selectedStudentId;
  int? _selectedPeriod;
  final _subjectController = TextEditingController();
  bool _isLoading = false;

  // Firestoreに授業データを保存する関数
  Future<void> _saveLesson() async {
    if (_selectedStudentId == null ||
        _selectedPeriod == null ||
        _subjectController.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('すべての項目を入力してください')));
      return;
    }

    setState(() {
      _isLoading = true;
    });

    await FirebaseFirestore.instance.collection('lessons').add({
      'studentId': _selectedStudentId,
      'instructorId': widget.instructorId,
      'subject': _subjectController.text,
      'date': Timestamp.fromDate(widget.initialDate),
      'period': _selectedPeriod,
      'status': '未実施',
    });

    if (!mounted) return;
    Navigator.of(context).pop(true); // 保存成功の合図としてtrueを返す
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新しい授業を追加'),
      content: SizedBox(
        width: 300, // ダイアログの幅を指定
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 生徒選択ドロップダウン
                  FutureBuilder<QuerySnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('students')
                        .where('status', isEqualTo: '受講中')
                        .get(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const SizedBox.shrink();
                      final studentDocs = snapshot.data!.docs;
                      return DropdownButtonFormField<String>(
                        initialValue: _selectedStudentId,
                        hint: const Text('生徒を選択'),
                        items: studentDocs.map((doc) {
                          final studentData =
                              doc.data() as Map<String, dynamic>;
                          return DropdownMenuItem<String>(
                            value: doc.id,
                            child: Text(studentData['name'] ?? '名前なし'),
                          );
                        }).toList(),
                        onChanged: (String? newValue) {
                          setState(() {
                            _selectedStudentId = newValue;
                          });
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  // コマ選択ドロップダウン
                  DropdownButtonFormField<int>(
                    initialValue: _selectedPeriod,
                    hint: const Text('コマを選択'),
                    items: [1, 2, 3, 4, 5].map((int period) {
                      return DropdownMenuItem<int>(
                        value: period,
                        child: Text('$period限'),
                      );
                    }).toList(),
                    onChanged: (int? newValue) {
                      setState(() {
                        _selectedPeriod = newValue;
                      });
                    },
                  ),
                  const SizedBox(height: 20),
                  // 科目入力欄
                  TextField(
                    controller: _subjectController,
                    decoration: const InputDecoration(labelText: '科目'),
                  ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('キャンセル'),
        ),
        ElevatedButton(onPressed: _saveLesson, child: const Text('保存')),
      ],
    );
  }
}
