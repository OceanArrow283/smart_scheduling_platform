// lib/screens/calendar_pattern_edit_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:table_calendar/table_calendar.dart';

class CalendarPatternEditScreen extends StatefulWidget {
  final DocumentSnapshot? pattern;
  const CalendarPatternEditScreen({super.key, this.pattern});

  @override
  State<CalendarPatternEditScreen> createState() =>
      _CalendarPatternEditScreenState();
}

class _CalendarPatternEditScreenState extends State<CalendarPatternEditScreen> {
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  DateTime _focusedDay = DateTime.now();
  Set<DateTime> _lessonDays = {};

  bool get _isEditing => widget.pattern != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final data = widget.pattern!.data() as Map<String, dynamic>;
      _nameController.text = data['patternName'] ?? '';
      final List<Timestamp> lessonTimestamps = List<Timestamp>.from(
        data['lessonDays'] ?? [],
      );
      _lessonDays = lessonTimestamps
          .map(
            (ts) => DateTime.utc(
              ts.toDate().year,
              ts.toDate().month,
              ts.toDate().day,
            ),
          )
          .toSet();
    }
  }

  Future<void> _savePattern() async {
    if (!_formKey.currentState!.validate()) return;

    final lessonTimestamps = _lessonDays
        .map((date) => Timestamp.fromDate(date))
        .toList();
    final data = {
      'patternName': _nameController.text,
      'lessonDays': lessonTimestamps,
    };

    if (_isEditing) {
      await widget.pattern!.reference.update(data);
    } else {
      await FirebaseFirestore.instance
          .collection('annual_calendar_patterns')
          .add(data);
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'パターンの編集' : '新しいパターンを作成'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _savePattern,
            tooltip: '保存',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'パターン名',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    (value == null || value.isEmpty) ? 'パターン名を入力してください' : null,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TableCalendar(
                  locale: 'ja_JP',
                  // 年間カレンダーとして、今年の1月1日から12月31日までを表示
                  firstDay: DateTime.utc(_focusedDay.year, 1, 1),
                  lastDay: DateTime.utc(_focusedDay.year, 12, 31),
                  focusedDay: _focusedDay,
                  headerStyle: const HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                  ),

                  // --- ここからが修正箇所 ---
                  // どの日付を「授業日」として扱うかを定義する
                  holidayPredicate: (day) {
                    return _lessonDays.contains(day);
                  },

                  // カレンダーの見た目を定義する
                  calendarStyle: CalendarStyle(
                    // 「休日」＝「授業日」の見た目
                    holidayDecoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    holidayTextStyle: const TextStyle(color: Colors.white),
                  ),

                  // --- ここまでが修正箇所 ---
                  onDaySelected: (selectedDay, focusedDay) {
                    setState(() {
                      final dayUtc = DateTime.utc(
                        selectedDay.year,
                        selectedDay.month,
                        selectedDay.day,
                      );
                      if (_lessonDays.contains(dayUtc)) {
                        _lessonDays.remove(dayUtc);
                      } else {
                        _lessonDays.add(dayUtc);
                      }
                      _focusedDay = focusedDay;
                    });
                  },
                  onPageChanged: (focusedDay) =>
                      setState(() => _focusedDay = focusedDay),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
