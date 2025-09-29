import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/course_application_model.dart';
import '../models/student_model.dart';
import '../models/course_period_model.dart';
import '../models/subject_model.dart';
import '../models/instructor_model.dart';
import '../providers/timetable_provider.dart';

class CourseApplicationScreen extends ConsumerStatefulWidget {
  const CourseApplicationScreen({super.key});

  @override
  ConsumerState<CourseApplicationScreen> createState() =>
      _CourseApplicationScreenState();
}

class _CourseApplicationScreenState
    extends ConsumerState<CourseApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedStudentId;
  String? _selectedPeriodId;
  final List<SubjectCount> _subjectCounts = [
    SubjectCount(subjectId: '', count: 0),
  ];

  // ★★★ ステップ2：State（状態）としての定義 ★★★
  // ユーザーの入力を保持する変数を、クラスの直下で定義します。
  bool _isOneOnOneHope = false;
  String? _preferredInstructorId;
  final int _priority = 99;

  bool _isSaving = false;

  Future<void> _saveApplication() async {
    if (!_formKey.currentState!.validate()) return;

    _subjectCounts.removeWhere((sc) => sc.subjectId.isEmpty || sc.count <= 0);

    if (_selectedStudentId == null ||
        _selectedPeriodId == null ||
        _subjectCounts.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('生徒、期間、科目を正しく入力してください。')));
      return;
    }

    setState(() {
      _isSaving = true;
    });

    // ★★★ ステップ1：データモデル（設計図）での定義 ★★★
    // CourseApplicationモデルのコンストラクタに、Stateの値を渡します。
    // （course_application_model.dartが正しく更新されていることが前提です）
    final newApplication = CourseApplication(
      id: '',
      studentId: _selectedStudentId!,
      coursePeriodId: _selectedPeriodId!,
      subjects: _subjectCounts,
      createdAt: Timestamp.now(),
      isOneOnOneHope: _isOneOnOneHope,
      preferredInstructorId: _preferredInstructorId,
      priority: _priority,
      status: 'pending',
    );

    try {
      await FirebaseFirestore.instance
          .collection('course_applications')
          .add(newApplication.toMap());

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('講習の申し込みを保存しました。')));
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('エラーが発生しました: $e')));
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
    final studentsAsync = ref.watch(studentsProvider);
    final periodsAsync = ref.watch(coursePeriodsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);
    final instructorsAsync = ref.watch(instructorsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('講習 申し込み')),
      body:
          (studentsAsync.isLoading ||
              periodsAsync.isLoading ||
              subjectsAsync.isLoading ||
              instructorsAsync.isLoading)
          ? const Center(child: CircularProgressIndicator())
          : (studentsAsync.hasError ||
                periodsAsync.hasError ||
                subjectsAsync.hasError ||
                instructorsAsync.hasError)
          ? const Center(child: Text('マスターデータの読み込みに失敗しました'))
          : Form(
              key: _formKey,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ... (生徒選択、期間選択のDropdownは変更なし)
                          DropdownButtonFormField<String>(
                            initialValue: _selectedStudentId,
                            hint: const Text('生徒を選択'),
                            items: studentsAsync.value!.map((Student s) {
                              return DropdownMenuItem(
                                value: s.id,
                                child: Text(s.name),
                              );
                            }).toList(),
                            onChanged: (val) =>
                                setState(() => _selectedStudentId = val),
                            validator: (val) =>
                                val == null ? '生徒を選択してください' : null,
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedPeriodId,
                            hint: const Text('講習期間を選択'),
                            items: periodsAsync.value!.map((CoursePeriod p) {
                              return DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name),
                              );
                            }).toList(),
                            onChanged: (val) =>
                                setState(() => _selectedPeriodId = val),
                            validator: (val) =>
                                val == null ? '期間を選択してください' : null,
                          ),
                          const Divider(height: 32),

                          // ★ 新しい設定項目
                          const Text(
                            '授業形式・優先度',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          CheckboxListTile(
                            title: const Text('1対1授業を希望する'),
                            value: _isOneOnOneHope,
                            onChanged: (value) {
                              setState(() {
                                _isOneOnOneHope = value ?? false;
                              });
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                            ),
                            child: DropdownButtonFormField<String>(
                              initialValue: _preferredInstructorId,
                              hint: const Text('希望講師 (任意)'),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: null,
                                  child: Text('希望なし'),
                                ),
                                ...instructorsAsync.value!.map((Instructor i) {
                                  return DropdownMenuItem(
                                    value: i.id,
                                    child: Text(i.name),
                                  );
                                }),
                              ],
                              onChanged: (val) =>
                                  setState(() => _preferredInstructorId = val),
                            ),
                          ),

                          // TODO: 優先度を設定するUIもここに追加
                          const SizedBox(height: 24),
                          const Text(
                            '受講科目',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Divider(),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _subjectCounts.length,
                            itemBuilder: (context, index) {
                              return _buildSubjectRow(
                                index,
                                subjectsAsync.value!,
                              );
                            },
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.add),
                            label: const Text('科目を追加'),
                            onPressed: () {
                              setState(() {
                                _subjectCounts.add(
                                  SubjectCount(subjectId: '', count: 0),
                                );
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  // ... (保存ボタン部分は変更なし)
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: _isSaving
                        ? const Center(child: CircularProgressIndicator())
                        : ElevatedButton.icon(
                            icon: const Icon(Icons.save),
                            label: const Text('この内容で申し込む'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 50),
                            ),
                            onPressed: _saveApplication,
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSubjectRow(int index, List<Subject> subjects) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          // 科目選択
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              initialValue: _subjectCounts[index].subjectId.isEmpty
                  ? null
                  : _subjectCounts[index].subjectId,
              hint: const Text('科目'),
              items: subjects.map((Subject s) {
                return DropdownMenuItem(value: s.id, child: Text(s.name));
              }).toList(),
              onChanged: (val) => setState(
                () => _subjectCounts[index] = SubjectCount(
                  subjectId: val!,
                  count: _subjectCounts[index].count,
                ),
              ),
              validator: (val) => (index == 0 && val == null) ? '必須' : null,
            ),
          ),
          const SizedBox(width: 8),
          // 回数入力
          Expanded(
            flex: 2,
            child: TextFormField(
              initialValue: _subjectCounts[index].count > 0
                  ? _subjectCounts[index].count.toString()
                  : '',
              decoration: const InputDecoration(
                labelText: '回数',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              onChanged: (val) => _subjectCounts[index] = SubjectCount(
                subjectId: _subjectCounts[index].subjectId,
                count: int.tryParse(val) ?? 0,
              ),
              validator: (val) =>
                  (index == 0 && (val == null || val.isEmpty)) ? '必須' : null,
            ),
          ),
          // 削除ボタン
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () {
              if (_subjectCounts.length > 1) {
                setState(() {
                  _subjectCounts.removeAt(index);
                });
              }
            },
          ),
        ],
      ),
    );
  }
}
