import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../models/course_period_model.dart';
import '../models/daily_availability_model.dart';
import '../models/timeslot_model.dart';
import '../providers/timetable_provider.dart';

class SetAvailabilityScreen extends ConsumerStatefulWidget {
  final String userId;
  final String userName;
  final String userType;

  const SetAvailabilityScreen({
    super.key,
    required this.userId,
    required this.userName,
    required this.userType,
  });

  @override
  ConsumerState<SetAvailabilityScreen> createState() =>
      _SetAvailabilityScreenState();
}

class _SetAvailabilityScreenState extends ConsumerState<SetAvailabilityScreen> {
  // 講習期間のIDと名前を管理する変数（Controllerは不要に）
  String? _selectedPeriodId;
  String _selectedPeriodName = '';

  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  final Map<String, Set<String>> _changedDailySlots = {};
  bool _isSaving = false;

  Future<void> _saveAvailabilities() async {
    if (_selectedPeriodId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('講習期間を選択してください。')));
      return;
    }
    if (_changedDailySlots.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('変更された日がありません。')));
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final dataToSave = _changedDailySlots.map(
      (key, value) => MapEntry(key, value.toList()),
    );

    try {
      final repository = ref.read(timetableRepositoryProvider);
      await repository.saveDailyAvailabilities(
        userId: widget.userId,
        userType: widget.userType,
        periodName: _selectedPeriodName, // 保存時には期間名を渡す
        dailySlotsMap: dataToSave,
      );

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('可能時間を保存しました。')));
      _changedDailySlots.clear();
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
    final periodsAsync = ref.watch(coursePeriodsProvider);
    final timeslotsAsync = ref.watch(timeslotsProvider);

    // 期間が選択されている場合のみ、可能時間データを取得
    final dailyAvailabilitiesAsync = _selectedPeriodId != null
        ? ref.watch(
            dailyAvailabilitiesProvider(
              DailyAvailabilityQuery(
                userId: widget.userId,
                periodName: _selectedPeriodName, // ★ 正しく選択された期間名を使用
                month: _focusedDay,
              ),
            ),
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.userName} の可能時間'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _isSaving ? null : _saveAvailabilities,
            tooltip: '変更を保存',
          ),
        ],
      ),
      body: Column(
        children: [
          // ドロップダウンで講習期間を選択
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: periodsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (err, stack) => const Text('期間リストの読込エラー'),
              data: (periods) => DropdownButtonFormField<String>(
                initialValue: _selectedPeriodId,
                hint: const Text('講習期間を選択してください'),
                items: periods.map((CoursePeriod p) {
                  return DropdownMenuItem(value: p.id, child: Text(p.name));
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedPeriodId = value;
                      _selectedPeriodName = periods
                          .firstWhere((p) => p.id == value)
                          .name;
                      _changedDailySlots.clear();
                    });
                  }
                },
              ),
            ),
          ),

          if (_selectedPeriodId != null) ...[
            TableCalendar(
              locale: 'ja_JP',
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: _calendarFormat,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              onFormatChanged: (format) {
                if (_calendarFormat != format) {
                  setState(() {
                    _calendarFormat = format;
                  });
                }
              },
              onPageChanged: (focusedDay) {
                setState(() {
                  _focusedDay = focusedDay;
                });
              },
              eventLoader: (day) {
                final dateString = DateFormat('yyyy-MM-dd').format(day);
                if (_changedDailySlots.containsKey(dateString)) {
                  return _changedDailySlots[dateString]!.isNotEmpty
                      ? [true]
                      : [];
                }
                if (dailyAvailabilitiesAsync != null &&
                    dailyAvailabilitiesAsync.hasValue) {
                  final events = dailyAvailabilitiesAsync.value ?? [];
                  final eventOnDay = events.firstWhere(
                    (e) => isSameDay(e.date, day),
                    orElse: () => DailyAvailability(
                      id: '',
                      date: day,
                      availableSlotIds: [],
                      userId: widget.userId, // ★ 追加
                    ),
                  );
                  return eventOnDay.availableSlotIds.isNotEmpty ? [true] : [];
                }
                return [];
              },
            ),
            const Divider(),
            Expanded(
              child: _buildTimeslotList(
                timeslotsAsync,
                dailyAvailabilitiesAsync,
              ),
            ),
          ] else
            const Expanded(child: Center(child: Text('まず講習期間を選択してください。'))),
        ],
      ),
    );
  }

  // ★ 以前修正した、完全な _buildTimeslotList メソッド
  Widget _buildTimeslotList(
    AsyncValue<List<Timeslot>> timeslotsAsync,
    AsyncValue<List<DailyAvailability>>? dailyAvailabilitiesAsync,
  ) {
    if (_selectedDay == null) {
      return const Center(child: Text('カレンダーから日付を選択してください。'));
    }
    if (timeslotsAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (timeslotsAsync.hasError) {
      return const Center(child: Text('時間帯データの読込に失敗しました。'));
    }

    final timeslots = timeslotsAsync.value!;
    final dateString = DateFormat('yyyy-MM-dd').format(_selectedDay!);

    Set<String> currentSelectedIds;
    if (_changedDailySlots.containsKey(dateString)) {
      currentSelectedIds = _changedDailySlots[dateString]!;
    } else {
      final availability = dailyAvailabilitiesAsync?.value?.firstWhere(
        (e) => isSameDay(e.date, _selectedDay),
        orElse: () => DailyAvailability(
          id: '',
          date: _selectedDay!,
          availableSlotIds: [],
          userId: widget.userId, // ★ 追加
        ),
      );
      currentSelectedIds = availability?.availableSlotIds.toSet() ?? {};
    }

    return ListView.builder(
      itemCount: timeslots.length,
      itemBuilder: (context, index) {
        final timeslot = timeslots[index];
        final isChecked = currentSelectedIds.contains(timeslot.id);

        return CheckboxListTile(
          title: Text(
            '${timeslot.name} (${timeslot.startTime}〜${timeslot.endTime})',
          ),
          value: isChecked,
          onChanged: (bool? value) {
            setState(() {
              final slots = Set<String>.from(currentSelectedIds);
              if (value == true) {
                slots.add(timeslot.id);
              } else {
                slots.remove(timeslot.id);
              }
              _changedDailySlots[dateString] = slots;
            });
          },
        );
      },
    );
  }
}
