import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';
import '../models/lesson_model.dart';

class AddLessonScreen extends StatefulWidget {
  final Lesson? originalLesson;
  const AddLessonScreen({super.key, this.originalLesson});

  @override
  State<AddLessonScreen> createState() => _AddLessonScreenState();
}

class _AddLessonScreenState extends State<AddLessonScreen> {
  final _formKey = GlobalKey<FormState>();

  // ★ 1. ID(String)ではなく、DocumentSnapshotそのものを保持するように変更
  DocumentSnapshot? _selectedStudent;
  DocumentSnapshot? _selectedSubject;
  DocumentSnapshot? _selectedInstructor;
  DocumentSnapshot? _selectedTimeslot;
  DateTime? _selectedDate;

  bool _isLoading = true;
  bool _isSaving = false;
  List<DocumentSnapshot> _students = [];
  List<DocumentSnapshot> _subjects = [];
  List<DocumentSnapshot> _instructors = [];
  List<DocumentSnapshot> _timeslots = [];

  @override
  void initState() {
    super.initState();
    _loadMasterData();
  }

  Future<void> _loadMasterData() async {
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
        FirebaseFirestore.instance
            .collection('instructors')
            .where('status', isEqualTo: '勤務')
            .get(),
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

          // ★ 2. 振替モードの場合、IDを元に初期値をDocumentSnapshotとして設定
          if (widget.originalLesson != null) {
            // firstWhereで見つからない場合のエラーを防ぐために、try-catchを追加
            try {
              _selectedStudent = _students.firstWhere(
                (doc) => doc.id == widget.originalLesson!.studentId,
              );
              _selectedSubject = _subjects.firstWhere(
                (doc) => doc.id == widget.originalLesson!.subjectId,
              );
            } catch (e) {
              // 該当する生徒や科目がマスターデータにない場合（例：退会済みなど）
              print('振替元のデータが見つかりませんでした: $e');
              // ここでエラーメッセージをユーザーに表示することも可能
            }
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('マスターデータの読込エラー: $e')));
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveLesson() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
    });

    try {
      // ★ 3. 選択されたDocumentSnapshotから直接データを取り出す
      final timeslotData = _selectedTimeslot!.data() as Map<String, dynamic>;
      final timeParts = (timeslotData['startTime'] as String).split(':');
      final hour = int.tryParse(timeParts[0]) ?? 0;
      final minute =
          int.tryParse(timeParts.length > 1 ? timeParts[1] : '0') ?? 0;

      final finalDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        hour,
        minute,
      );

      if (widget.originalLesson != null) {
        // --- ▼▼▼ ここからが変更箇所 ▼▼▼ ---
        // 振替授業の場合
        final batch = FirebaseFirestore.instance.batch();
        final newLessonRef = FirebaseFirestore.instance
            .collection('lessons')
            .doc();
        final originalLessonRef = FirebaseFirestore.instance
            .collection('lessons')
            .doc(widget.originalLesson!.id);

        // 新しい振替授業を作成
        batch.set(newLessonRef, {
          'date': Timestamp.fromDate(finalDateTime),
          'studentId': _selectedStudent!.id,
          'subjectId': _selectedSubject!.id,
          'instructorId': _selectedInstructor!.id,
          'timeslotId': _selectedTimeslot!.id,
          'lessonType': '振替',
          'attendanceStatus': '未実施',
          'isOneOnOne': true,
          'priority': 1,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // ★★★ 変更点①: まずはバッチをコミットして振替授業を作成する ★★★
        await batch.commit();

        if (!mounted) return;

        // ★★★ 変更点②: 元の授業の扱いをユーザーに確認するダイアログを表示 ★★★
        final deleteOriginal = await showDialog<bool>(
          context: context,
          barrierDismissible: false, // ダイアログ外のタップで閉じないようにする
          builder: (context) => AlertDialog(
            title: const Text('振替授業の登録完了'),
            content: const Text('元の欠席授業をどうしますか？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('「振替済」として残す'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('削除する'),
              ),
            ],
          ),
        );

        // ★★★ 変更点③: ユーザーの選択に応じて処理を分岐 ★★★
        if (deleteOriginal == true) {
          // 元の授業を削除
          await originalLessonRef.delete();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('振替授業を登録し、元の授業を削除しました。')),
          );
        } else {
          // 元の授業を「振替済」に更新
          await originalLessonRef.update({'attendanceStatus': '振替済'});
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('振替授業を登録しました。')));
        }
      } else {
        // 単発授業の場合
        await FirebaseFirestore.instance.collection('lessons').add({
          'date': Timestamp.fromDate(finalDateTime),
          'studentId': _selectedStudent!.id,
          'subjectId': _selectedSubject!.id,
          'instructorId': _selectedInstructor!.id,
          'timeslotId': _selectedTimeslot!.id,
          'lessonType': '単発',
          'attendanceStatus': '未実施',
          'isOneOnOne': true,
          'priority': 50,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('単発授業を登録しました。')));
      }

      if (mounted) {
        // 振替の場合は2回popして一覧まで戻る、単発なら1回
        if (widget.originalLesson != null) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          // TODO: ここでホーム画面に遷移させたり、特定の画面に戻る処理を追加
        } else {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存エラー: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTransferMode = widget.originalLesson != null;
    final appBarTitle = isTransferMode ? '振替授業の登録' : '単発授業の登録';

    return Scaffold(
      appBar: AppBar(title: Text(appBarTitle)),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  // ★ 4. DropdownButtonFormFieldの型と値をDocumentSnapshotに変更
                  DropdownButtonFormField<DocumentSnapshot>(
                    initialValue: _selectedStudent,
                    hint: const Text('生徒を選択'),
                    items: _students.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return DropdownMenuItem(
                        value: doc,
                        child: Text(data['name'] ?? '名前なし'),
                      );
                    }).toList(),
                    onChanged: isTransferMode
                        ? null
                        : (value) => setState(() => _selectedStudent = value),
                    validator: (v) => v == null ? '生徒を選択してください' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<DocumentSnapshot>(
                    initialValue: _selectedSubject,
                    hint: const Text('科目を選択'),
                    items: _subjects.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return DropdownMenuItem(
                        value: doc,
                        child: Text(data['name'] ?? '名前なし'),
                      );
                    }).toList(),
                    onChanged: isTransferMode
                        ? null
                        : (value) => setState(() => _selectedSubject = value),
                    validator: (v) => v == null ? '科目を選択してください' : null,
                  ),
                  const Divider(height: 32),
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('授業日'),
                    subtitle: Text(
                      _selectedDate == null
                          ? '日付を選択'
                          : DateFormat('yyyy/MM/dd').format(_selectedDate!),
                    ),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime.now().subtract(
                          const Duration(days: 30),
                        ),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<DocumentSnapshot>(
                    initialValue: _selectedTimeslot,
                    hint: const Text('時限を選択'),
                    items: _timeslots.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return DropdownMenuItem(
                        value: doc,
                        child: Text(data['name'] ?? '名前なし'),
                      );
                    }).toList(),
                    onChanged: (value) =>
                        setState(() => _selectedTimeslot = value),
                    validator: (v) => v == null ? '時限を選択してください' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<DocumentSnapshot>(
                    initialValue: _selectedInstructor,
                    hint: const Text('担当講師を選択'),
                    items: _instructors.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return DropdownMenuItem(
                        value: doc,
                        child: Text(data['name'] ?? '名前なし'),
                      );
                    }).toList(),
                    onChanged: (value) =>
                        setState(() => _selectedInstructor = value),
                    validator: (v) => v == null ? '講師を選択してください' : null,
                  ),
                  const SizedBox(height: 32),
                  _isSaving
                      ? const Center(child: CircularProgressIndicator())
                      : ElevatedButton.icon(
                          icon: const Icon(Icons.save),
                          label: const Text('この内容で登録する'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          onPressed: _saveLesson,
                        ),
                ],
              ),
            ),
    );
  }
}
