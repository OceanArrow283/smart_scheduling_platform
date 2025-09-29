import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/lesson_model.dart';
import '../models/instructor_model.dart';
import '../models/timeslot_model.dart';
import '../providers/timetable_provider.dart';

class AssignLessonScreen extends ConsumerStatefulWidget {
  final Lesson lesson;
  const AssignLessonScreen({super.key, required this.lesson});

  @override
  ConsumerState<AssignLessonScreen> createState() => _AssignLessonScreenState();
}

class _AssignLessonScreenState extends ConsumerState<AssignLessonScreen> {
  DateTime? _selectedDate;
  String? _selectedTimeslotId;
  String? _selectedInstructorId;
  bool _isSaving = false;

  // instructorIdが有効な値の場合のみ初期値として設定
  @override
  void initState() {
    super.initState();
    if (widget.lesson.instructorId.isNotEmpty) {
      _selectedInstructorId = widget.lesson.instructorId;
    }
  }

  Future<void> _assignLesson() async {
    if (_selectedDate == null ||
        _selectedTimeslotId == null ||
        _selectedInstructorId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('すべての日時と講師を選択してください。')));
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final timeslots = await ref.read(timeslotsProvider.future);
      final selectedTimeslot = timeslots.firstWhere(
        (t) => t.id == _selectedTimeslotId,
      );

      // 文字列から時間と分を安全に解析
      final timeParts = selectedTimeslot.startTime.split(':');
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

      await FirebaseFirestore.instance
          .collection('lessons')
          .doc(widget.lesson.id)
          .update({
            'date': Timestamp.fromDate(finalDateTime),
            'timeslotId': _selectedTimeslotId,
            'instructorId': _selectedInstructorId,
            'updatedAt': FieldValue.serverTimestamp(),
          });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('授業を配置しました。')));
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
    final instructorsAsync = ref.watch(instructorsProvider);
    final timeslotsAsync = ref.watch(timeslotsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('授業を配置')),
      body: (instructorsAsync.isLoading || timeslotsAsync.isLoading)
          ? const Center(child: CircularProgressIndicator())
          : (instructorsAsync.hasError || timeslotsAsync.hasError)
          ? const Center(child: Text('データの読み込みに失敗しました'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('授業日'),
                    subtitle: Text(
                      _selectedDate == null
                          ? '日付を選択してください'
                          : DateFormat('yyyy年MM月dd日').format(_selectedDate!),
                    ),
                    onTap: () async {
                      final pickedDate = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime.now().subtract(
                          const Duration(days: 30),
                        ),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (pickedDate != null) {
                        setState(() {
                          _selectedDate = pickedDate;
                        });
                      }
                    },
                  ),
                  const Divider(),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedTimeslotId,
                    hint: const Text('時間帯を選択'),
                    items: timeslotsAsync.value!.map((Timeslot timeslot) {
                      return DropdownMenuItem<String>(
                        value: timeslot.id,
                        child: Text(
                          '${timeslot.name} (${timeslot.startTime}〜)',
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedTimeslotId = value;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedInstructorId,
                    hint: const Text('担当講師を選択'),
                    items: instructorsAsync.value!.map((Instructor instructor) {
                      return DropdownMenuItem<String>(
                        value: instructor.id,
                        child: Text(instructor.name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedInstructorId = value;
                      });
                    },
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('この日時に配置する'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: _isSaving ? null : _assignLesson,
                  ),
                  if (_isSaving)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8.0),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
