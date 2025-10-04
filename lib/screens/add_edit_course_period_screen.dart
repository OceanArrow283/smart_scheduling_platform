import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart';
import '../models/course_period_model.dart';

class AddEditCoursePeriodScreen extends StatefulWidget {
  // 一覧画面から既存のCoursePeriodが渡された場合は「編集モード」になる
  final CoursePeriod? coursePeriod;

  const AddEditCoursePeriodScreen({super.key, this.coursePeriod});

  @override
  State<AddEditCoursePeriodScreen> createState() =>
      _AddEditCoursePeriodScreenState();
}

class _AddEditCoursePeriodScreenState extends State<AddEditCoursePeriodScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // 編集モードの場合、既存のデータで初期化する
    _nameController = TextEditingController(
      text: widget.coursePeriod?.name ?? '',
    );
    _startDate = widget.coursePeriod?.startDate;
    _endDate = widget.coursePeriod?.endDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _savePeriod() async {
    // バリデーション（入力チェック）を実行
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('開始日と終了日を選択してください。')));
      return;
    }
    if (_startDate!.isAfter(_endDate!)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('終了日は開始日より後の日付を選択してください。')));
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final newPeriod = CoursePeriod(
      id: widget.coursePeriod?.id ?? '', // 新規の場合はIDは空
      name: _nameController.text.trim(),
      startDate: _startDate!,
      endDate: _endDate!,
    );

    try {
      final collection = FirebaseFirestore.instance.collection(
        'course_periods',
      );
      if (widget.coursePeriod == null) {
        // 新規作成
        await collection.add(newPeriod.toMap());
      } else {
        // 更新
        await collection.doc(newPeriod.id).update(newPeriod.toMap());
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '講習期間を${widget.coursePeriod == null ? '追加' : '更新'}しました。',
          ),
        ),
      );
      Navigator.of(context).pop(); // 成功したら画面を閉じる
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
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.coursePeriod == null ? '講習期間の追加' : '講習期間の編集'),
      ),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 期間名の入力フォーム
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: '講習期間の名前 (例: 2025年 夏期講習)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '名前を入力してください。';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // 開始日の選択
              ListTile(
                leading: const Icon(Icons.date_range),
                title: const Text('開始日'),
                subtitle: Text(
                  _startDate == null
                      ? '日付を選択'
                      : DateFormat('yyyy年MM月dd日').format(_startDate!),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _startDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() {
                      _startDate = picked;
                    });
                  }
                },
              ),
              // 終了日の選択
              ListTile(
                leading: const Icon(Icons.date_range),
                title: const Text('終了日'),
                subtitle: Text(
                  _endDate == null
                      ? '日付を選択'
                      : DateFormat('yyyy年MM月dd日').format(_endDate!),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _endDate ?? _startDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() {
                      _endDate = picked;
                    });
                  }
                },
              ),
              const SizedBox(height: 32),
              // 保存ボタン
              _isSaving
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      icon: const Icon(Icons.save),
                      label: const Text('保存する'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _savePeriod,
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
