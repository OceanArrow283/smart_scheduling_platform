import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:smart_scheduling_platform/models/date_range_model.dart';
import 'package:smart_scheduling_platform/providers/timetable_provider.dart'; // DateRangeを使うため

// --- 1. 期間の種類を定義 ---
enum CounterPeriodType { monthly, yearly, coursePeriod }

// --- 2. どのタブが選択されているかを管理する Provider ---
final counterPeriodTypeProvider = StateProvider<CounterPeriodType>(
  (ref) => CounterPeriodType.monthly,
);

// --- 3. 月別・年別で、どの年月が選択されているかを管理する Provider ---
// 初期値は現在の月
final counterSelectedDateProvider = StateProvider<DateTime>(
  (ref) => DateTime.now(),
);

// --- 4. 最終的な集計期間(DateRange)を計算する Provider ---
// 上記のProviderたちの状態を監視し、それに応じて開始日と終了日を決定する
final counterDateRangeProvider = Provider<DateRange>((ref) {
  final periodType = ref.watch(counterPeriodTypeProvider);
  final selectedDate = ref.watch(counterSelectedDateProvider);

  switch (periodType) {
    case CounterPeriodType.monthly:
      // 月別: 選択された月の1日から、次の月の1日の直前まで
      final startOfMonth = DateTime(selectedDate.year, selectedDate.month, 1);
      final endOfMonth = DateTime(selectedDate.year, selectedDate.month + 1, 1);
      return DateRange(start: startOfMonth, end: endOfMonth);

    case CounterPeriodType.yearly:
      // 年度別: 今年度の4月1日から来年の3月31日まで
      // (日本の年度は4月始まりと仮定)
      int year = selectedDate.month >= 4
          ? selectedDate.year
          : selectedDate.year - 1;
      final startOfFiscalYear = DateTime(year, 4, 1);
      final endOfFiscalYear = DateTime(year + 1, 4, 1);
      return DateRange(start: startOfFiscalYear, end: endOfFiscalYear);

    case CounterPeriodType.coursePeriod:
      // TODO: 講習期間別のロジックは後で実装
      // 現時点では、月別と同じ範囲を返しておく
      final startOfMonth = DateTime(selectedDate.year, selectedDate.month, 1);
      final endOfMonth = DateTime(selectedDate.year, selectedDate.month + 1, 1);
      return DateRange(start: startOfMonth, end: endOfMonth);
  }
});
