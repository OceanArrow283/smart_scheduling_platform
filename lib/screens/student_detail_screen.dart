// lib/screens/student_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class StudentDetailScreen extends StatefulWidget {
  final String studentId;

  const StudentDetailScreen({super.key, required this.studentId});

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  final _nameController = TextEditingController();
  final _gradeController = TextEditingController();
  final _campusNameController = TextEditingController();
  String _status = '受講中';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchStudentData();
  }

  Future<void> _fetchStudentData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('students')
          .doc(widget.studentId)
          .get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        _nameController.text = data['name'] ?? '';
        _gradeController.text = data['grade'] ?? '';
        _campusNameController.text = data['campusName'] ?? '';
        setState(() {
          _status = data['status'] ?? '受講中';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _updateStudent() async {
    await FirebaseFirestore.instance
        .collection('students')
        .doc(widget.studentId)
        .update({
          'name': _nameController.text,
          'grade': _gradeController.text,
          'campusName': _campusNameController.text,
          'status': _status,
        });
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _deleteStudent() async {
    await FirebaseFirestore.instance
        .collection('students')
        .doc(widget.studentId)
        .delete();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('生徒情報の編集'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('確認'),
                  content: const Text('この生徒を削除しますか？'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('いいえ'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _deleteStudent();
                      },
                      child: const Text('はい'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: '名前'),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _gradeController,
                    decoration: const InputDecoration(labelText: '学年'),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _campusNameController,
                    decoration: const InputDecoration(labelText: '所属校舎'),
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'ステータス'),
                    items: ['受講中', '休会', '退会', '体験'].map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _status = newValue;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: _updateStudent,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text('変更を保存'),
                  ),
                ],
              ),
            ),
    );
  }
}
