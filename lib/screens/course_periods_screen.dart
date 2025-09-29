import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/course_period_model.dart';
import 'add_edit_course_period_screen.dart';

class CoursePeriodsScreen extends StatelessWidget {
  const CoursePeriodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('講習期間マスタ設定')),
      // StreamBuilderを使って、Firestoreの変更をリアルタイムに画面に反映させる
      body: StreamBuilder<QuerySnapshot>(
        // 'course_periods'コレクションを、'startDate'（開始日）の昇順で取得
        stream: FirebaseFirestore.instance
            .collection('course_periods')
            .orderBy('startDate')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('データの読み込みに失敗しました。'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('講習期間がまだ登録されていません。\n右下のボタンから追加してください。'),
            );
          }

          final periodDocs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: periodDocs.length,
            itemBuilder: (context, index) {
              final period = CoursePeriod.fromFirestore(periodDocs[index]);

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: ListTile(
                  title: Text(
                    period.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${DateFormat('yyyy/MM/dd').format(period.startDate)} 〜 ${DateFormat('yyyy/MM/dd').format(period.endDate)}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () {
                    // タップしたら、既存のデータを渡して編集画面に移動
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            AddEditCoursePeriodScreen(coursePeriod: period),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
      // 新規追加ボタン
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          // タップしたら、データを渡さずに（新規モードで）追加画面に移動
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const AddEditCoursePeriodScreen(),
            ),
          );
        },
      ),
    );
  }
}
