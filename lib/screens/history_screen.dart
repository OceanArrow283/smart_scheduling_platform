// lib/screens/history_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('時間割 変更履歴')),
      body: StreamBuilder<QuerySnapshot>(
        // createdAtフィールドで降順に並び替え、最新の履歴を一番上に表示
        stream: FirebaseFirestore.instance
            .collection('history')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('履歴がありません'));
          }

          final historyDocs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: historyDocs.length,
            itemBuilder: (context, index) {
              final historyData =
                  historyDocs[index].data() as Map<String, dynamic>;
              final timestamp = (historyData['createdAt'] as Timestamp)
                  .toDate();
              final formattedDate = DateFormat(
                'yyyy/MM/dd HH:mm',
              ).format(timestamp);

              return ListTile(
                leading: const Icon(Icons.history),
                title: Text(historyData['details'] ?? '詳細不明'),
                subtitle: Text(
                  '$formattedDate by ${historyData['user'] ?? '不明なユーザー'}',
                ),
              );
            },
          );
        },
      ),
    );
  }
}
