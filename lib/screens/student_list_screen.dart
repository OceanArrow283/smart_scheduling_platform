// lib/screens/student_list_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_student_screen.dart';
import 'set_availability_screen.dart';

class StudentListScreen extends StatelessWidget {
  const StudentListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('生徒一覧')),
      body: FutureBuilder<List<QuerySnapshot>>(
        future: Future.wait([
          FirebaseFirestore.instance.collection('schools').get(),
          FirebaseFirestore.instance.collection('grades').get(),
        ]),
        builder: (context, snapshots) {
          if (snapshots.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshots.hasError) {
            return const Center(child: Text('マスターデータの読み込みに失敗しました'));
          }
          if (!snapshots.hasData || snapshots.data!.length < 2) {
            return const Center(child: Text('校舎または学年の設定がありません。'));
          }

          final schoolMap = {
            for (var doc in snapshots.data![0].docs)
              doc.id: (doc.data() as Map<String, dynamic>)['name'] ?? '名前なし',
          };
          final gradeMap = {
            for (var doc in snapshots.data![1].docs)
              doc.id: (doc.data() as Map<String, dynamic>)['name'] ?? '学年なし',
          };

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('students')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, studentSnapshot) {
              if (studentSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (studentSnapshot.hasError) {
                return const Center(child: Text('生徒情報の取得中にエラーが発生しました'));
              }
              if (!studentSnapshot.hasData ||
                  studentSnapshot.data!.docs.isEmpty) {
                return const Center(child: Text('生徒がまだ登録されていません。'));
              }

              final studentDocs = studentSnapshot.data!.docs;
              // アプリ側での並べ替えロジックはそのまま
              studentDocs.sort((a, b) {
                final aData = a.data() as Map<String, dynamic>?;
                final bData = b.data() as Map<String, dynamic>?;
                if (aData == null || bData == null) return 0;
                final aStatus = aData['status'] ?? '受講中';
                final bStatus = bData['status'] ?? '受講中';
                int statusCompare = aStatus.compareTo(bStatus);
                if (statusCompare != 0) return statusCompare;
                final aName = aData['name'] ?? '';
                final bName = bData['name'] ?? '';
                return aName.compareTo(bName);
              });

              return ListView.builder(
                itemCount: studentDocs.length,
                itemBuilder: (context, index) {
                  final studentDoc = studentDocs[index];
                  final studentData =
                      studentDoc.data() as Map<String, dynamic>?;

                  if (studentData == null) {
                    return const SizedBox.shrink();
                  }

                  final studentId = studentDoc.id;
                  final studentName = studentData['name'] ?? '名前なし';
                  final schoolName =
                      schoolMap[studentData['schoolId']] ?? '未所属';
                  final gradeName = gradeMap[studentData['gradeId']] ?? '学年未設定';
                  final status = studentData['status'] ?? '受講中';
                  final statusColor = _getStatusColor(status);
                  final isInactive = status == '休会' || status == '退会';

                  return ListTile(
                    leading: Icon(
                      Icons.person_outline,
                      color: isInactive ? Colors.grey : null,
                    ),
                    title: Text(
                      studentName,
                      style: TextStyle(color: isInactive ? Colors.grey : null),
                    ),
                    subtitle: Text(
                      '$gradeName / $schoolName',
                      style: TextStyle(color: isInactive ? Colors.grey : null),
                    ),
                    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
                    // ★ 修正点: Rowを使って2つのウィジェットを横に並べる
                    // ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min, // Rowが必要な最小限の幅になるようにする
                      children: [
                        // 既存のステータスChip
                        Chip(
                          label: Text(status),
                          backgroundColor: statusColor.withOpacity(0.2),
                          labelStyle: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                          ),
                          side: BorderSide(color: statusColor.withOpacity(0.5)),
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        ),
                        // 可能時間設定ボタン
                        IconButton(
                          icon: const Icon(
                            Icons.event_available,
                            color: Colors.green,
                          ),
                          tooltip: '可能時間を設定',
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => SetAvailabilityScreen(
                                  userId: studentId,
                                  userName: studentName,
                                  userType: 'student',
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          // 生徒の編集画面へ遷移（既存のロジックを維持）
                          builder: (context) =>
                              AddStudentScreen(student: studentDoc),
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const AddStudentScreen()),
          );
        },
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case '休会':
        return Colors.orange;
      case '退会':
        return Colors.red;
      case '受講中':
      default:
        return Colors.green;
    }
  }
}
