import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// 定数を定義
const List<String> weekdays = ['月', '火', '水', '木', '金', '土', '日'];

class SchoolSettingsScreen extends StatefulWidget {
  const SchoolSettingsScreen({super.key});

  @override
  State<SchoolSettingsScreen> createState() => _SchoolSettingsScreenState();
}

class _SchoolSettingsScreenState extends State<SchoolSettingsScreen> {
  String? _selectedSchoolId;
  String? _selectedSchoolName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedSchoolName == null ? '校舎を選択' : '$_selectedSchoolName の設定',
        ),
      ),
      body: _selectedSchoolId == null
          ? _buildSchoolSelectionList()
          : _buildSchoolSettingsForm(),
    );
  }

  // --- 校舎選択リスト（変更なし） ---
  Widget _buildSchoolSelectionList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('schools')
          .orderBy('createdAt')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                '設定を変更したい校舎を選択してください。',
                style: TextStyle(fontSize: 16),
              ),
            ),
            ...snapshot.data!.docs.map((doc) {
              final schoolName = (doc.data() as Map<String, dynamic>)['name'];
              return ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(schoolName),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  setState(() {
                    _selectedSchoolId = doc.id;
                    _selectedSchoolName = schoolName;
                  });
                },
              );
            }),
          ],
        );
      },
    );
  }

  // --- 設定フォーム（変更なし） ---
  Widget _buildSchoolSettingsForm() {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        WeeklyClosedDayPattern(schoolId: _selectedSchoolId!),
        const Divider(height: 32),
        MonthlyFixedClosedDayPattern(schoolId: _selectedSchoolId!),
        const Divider(height: 32),
        ListTile(
          title: const Text('パターン3: 単発の休校日設定'),
          subtitle: const Text('カレンダーから個別の休校日を設定します。'),
          trailing: const Icon(Icons.calendar_today),
          onTap: () {
            // TODO: ここから既存のClosedDaysScreenに遷移させる
          },
        ),
        const SizedBox(height: 24),
        TextButton(
          child: const Text('<< 校舎選択に戻る'),
          onPressed: () {
            setState(() {
              _selectedSchoolId = null;
              _selectedSchoolName = null;
            });
          },
        ),
      ],
    );
  }
}

// --- ここから下が修正箇所 ---

// --- パターン1: 毎週の定休日ウィジェット【修正版】 ---
class WeeklyClosedDayPattern extends StatelessWidget {
  final String schoolId;
  const WeeklyClosedDayPattern({super.key, required this.schoolId});

  // Firestoreのドキュメントへの参照
  DocumentReference get _docRef => FirebaseFirestore.instance
      .collection('school_closed_day_settings')
      .doc('${schoolId}_pattern_1');

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _docRef.snapshots(),
      builder: (context, snapshot) {
        // Firestoreから取得した現在の設定値
        final Set<String> selectedWeekdays =
            (snapshot.hasData && snapshot.data!.exists)
            ? List<String>.from(
                (snapshot.data!.data() as Map<String, dynamic>)['weekdays'] ??
                    [],
              ).toSet()
            : {};

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'パターン1: 毎週の定休日',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                // データがまだない場合はローディング表示
                if (!snapshot.hasData)
                  const Center(child: CircularProgressIndicator()),
                if (snapshot.hasData)
                  Wrap(
                    spacing: 8.0,
                    children: weekdays.map((day) {
                      return FilterChip(
                        label: Text(day),
                        selected: selectedWeekdays.contains(day),
                        onSelected: (isSelected) {
                          // 現在の状態をコピーして、変更を加える
                          final updatedWeekdays = Set<String>.from(
                            selectedWeekdays,
                          );
                          if (isSelected) {
                            updatedWeekdays.add(day);
                          } else {
                            updatedWeekdays.remove(day);
                          }
                          // 変更後の状態でFirestoreを更新する
                          _docRef.set({'weekdays': updatedWeekdays.toList()});
                        },
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// --- パターン2: 毎月の固定休ウィジェット【修正版】 ---
class MonthlyFixedClosedDayPattern extends StatelessWidget {
  final String schoolId;
  const MonthlyFixedClosedDayPattern({super.key, required this.schoolId});

  // Firestoreのドキュメントへの参照
  DocumentReference get _docRef => FirebaseFirestore.instance
      .collection('school_closed_day_settings')
      .doc('${schoolId}_pattern_2');

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _docRef.snapshots(),
      builder: (context, snapshot) {
        // Firestoreから取得した現在の設定値
        final Set<int> selectedDates =
            (snapshot.hasData && snapshot.data!.exists)
            ? List<int>.from(
                (snapshot.data!.data() as Map<String, dynamic>)['dates'] ?? [],
              ).toSet()
            : {};

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'パターン2: 毎月の固定休',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text(
                  '月末など、授業を行わない日付を選択してください。',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 8),
                if (!snapshot.hasData)
                  const Center(child: CircularProgressIndicator()),
                if (snapshot.hasData)
                  Wrap(
                    spacing: 8.0,
                    runSpacing: 4.0,
                    children: List.generate(31, (i) => i + 1).map((date) {
                      return FilterChip(
                        label: Text('$date日'),
                        selected: selectedDates.contains(date),
                        onSelected: (isSelected) {
                          final updatedDates = Set<int>.from(selectedDates);
                          if (isSelected) {
                            updatedDates.add(date);
                          } else {
                            updatedDates.remove(date);
                          }
                          _docRef.set({'dates': updatedDates.toList()});
                        },
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
