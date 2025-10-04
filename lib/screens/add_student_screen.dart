import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddStudentScreen extends StatefulWidget {
  final DocumentSnapshot? student;
  const AddStudentScreen({super.key, this.student});

  @override
  State<AddStudentScreen> createState() => _AddStudentScreenState();
}

class _AddStudentScreenState extends State<AddStudentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  // State variables
  String? _selectedSchoolId;
  List<DropdownMenuItem<String>> _schoolItems = [];
  bool _isSchoolListLoading = true;

  String? _selectedGradeId;
  List<DropdownMenuItem<String>> _gradeItems = [];
  bool _isGradeListLoading = true;

  String _selectedStatus = '受講中';
  final List<String> _statusOptions = ['受講中', '休会', '退会'];

  bool get _isEditing => widget.student != null;

  @override
  void initState() {
    super.initState();
    // 画面初期化時に、校舎と学年の両方のデータを並行して取得
    Future.wait([_fetchSchools(), _fetchGrades()]).then((_) {
      // 両方のデータ読み込みが完了してから、編集モードの処理を行う
      if (_isEditing) {
        final data = widget.student!.data() as Map<String, dynamic>;
        _nameController.text = data['name'] ?? '';

        // 既存のデータをフォームにセット
        final schoolExists = _schoolItems.any(
          (item) => item.value == data['schoolId'],
        );
        if (schoolExists) _selectedSchoolId = data['schoolId'];

        final gradeExists = _gradeItems.any(
          (item) => item.value == data['gradeId'],
        );
        if (gradeExists) _selectedGradeId = data['gradeId'];

        if (data.containsKey('status')) _selectedStatus = data['status'];

        // 画面に初期値を反映させる
        setState(() {});
      }
    });
  }

  // --- ★ここからが追加・修正部分 ---

  // Firestoreから校舎リストを取得する関数
  Future<void> _fetchSchools() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .orderBy('createdAt')
          .get();
      final items = snapshot.docs.map((doc) {
        return DropdownMenuItem<String>(
          value: doc.id,
          child: Text((doc.data())['name']),
        );
      }).toList();
      if (mounted) {
        setState(() {
          _schoolItems = items;
          _isSchoolListLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSchoolListLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('校舎リストの読み込みに失敗しました: $e')));
      }
    }
  }

  // Firestoreから学年リストを取得する関数 (★これが抜けていました)
  Future<void> _fetchGrades() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('grades')
          .orderBy('orderIndex')
          .get();
      final items = snapshot.docs.map((doc) {
        return DropdownMenuItem<String>(
          value: doc.id,
          child: Text((doc.data())['name']),
        );
      }).toList();
      if (mounted) {
        setState(() {
          _gradeItems = items;
          _isGradeListLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isGradeListLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('学年リストの読み込みに失敗しました: $e')));
      }
    }
  }

  // 保存処理を修正
  Future<void> _saveStudent() async {
    if (_formKey.currentState!.validate()) {
      final data = {
        'name': _nameController.text,
        'gradeId': _selectedGradeId, // ★'grade'を'gradeId'に変更
        'schoolId': _selectedSchoolId,
        'status': _selectedStatus,
        'createdAt':
            _isEditing &&
                (widget.student!.data() as Map).containsKey('createdAt')
            ? widget.student!['createdAt']
            : FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      // (try-catchブロックは変更なし)
      try {
        if (_isEditing) {
          await widget.student!.reference.update(data);
        } else {
          await FirebaseFirestore.instance.collection('students').add(data);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_isEditing ? '生徒情報を更新しました' : '生徒を登録しました')),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('エラー: $e')));
        }
      }
    }
  }

  // (dispose, deleteStudent 関数は変更なし)
  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _deleteStudent() async {
    // 削除処理の実装
  }

  // --- ★ここまでが追加・修正部分 ---

  @override
  Widget build(BuildContext context) {
    // 画面全体のローディング状態を判定
    final isLoading = _isSchoolListLoading || _isGradeListLoading;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '生徒情報の編集' : '新しい生徒を登録'),

        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _deleteStudent,
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '生徒名',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? '生徒名を入力してください' : null,
                    ),
                    const SizedBox(height: 16),
                    // 学年プルダウン
                    DropdownButtonFormField<String>(
                      initialValue: _selectedGradeId,
                      hint: const Text('学年を選択'),
                      items: _gradeItems,
                      onChanged: (v) => setState(() => _selectedGradeId = v),
                      validator: (v) => v == null ? '学年を選択してください' : null,
                      decoration: const InputDecoration(
                        labelText: '学年',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // 校舎プルダウン
                    DropdownButtonFormField<String>(
                      initialValue: _selectedSchoolId,
                      hint: const Text('所属校舎を選択'),
                      items: _schoolItems,
                      onChanged: (v) => setState(() => _selectedSchoolId = v),
                      validator: (v) => v == null ? '所属校舎を選択してください' : null,
                      decoration: const InputDecoration(
                        labelText: '所属校舎',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // ステータスプルダウン
                    DropdownButtonFormField<String>(
                      initialValue: _selectedStatus,
                      items: _statusOptions.map((String status) {
                        return DropdownMenuItem<String>(
                          value: status,
                          child: Text(status),
                        );
                      }).toList(),
                      onChanged: (value) =>
                          setState(() => _selectedStatus = value!),
                      decoration: const InputDecoration(
                        labelText: 'ステータス',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: _saveStudent,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(_isEditing ? '更新する' : '登録する'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
