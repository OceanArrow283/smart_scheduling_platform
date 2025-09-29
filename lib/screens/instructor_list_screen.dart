// lib/screens/instructor_list_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_instructor_screen.dart';
import 'instructor_detail_screen.dart';
import 'set_availability_screen.dart';

class InstructorListScreen extends StatefulWidget {
  const InstructorListScreen({super.key});

  @override
  State<InstructorListScreen> createState() => _InstructorListScreenState();
}

class _InstructorListScreenState extends State<InstructorListScreen> {
  String _selectedStatus = '勤務';

  // Firestoreのクエリをストリームとして取得する
  Stream<QuerySnapshot> _getInstructorsStream() {
    return FirebaseFirestore.instance
        .collection('instructors')
        .where('status', isEqualTo: _selectedStatus)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('講師一覧'),
        actions: [
          DropdownButton<String>(
            value: _selectedStatus,
            onChanged: (String? newValue) {
              if (newValue != null) {
                setState(() {
                  _selectedStatus = newValue;
                });
              }
            },
            items: <String>['勤務', '休職', '退職'].map<DropdownMenuItem<String>>((
              String value,
            ) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value, style: const TextStyle(color: Colors.white)),
              );
            }).toList(),
            dropdownColor: Colors.blue,
            iconEnabledColor: Colors.white,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _getInstructorsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('該当する講師がいません'));
          }

          final instructorDocs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: instructorDocs.length,
            itemBuilder: (context, index) {
              final instructorData =
                  instructorDocs[index].data() as Map<String, dynamic>;
              final instructorId = instructorDocs[index].id;
              final instructorName = instructorData['name'] ?? '名前なし';

              // ここでinstructorNameを使用して、ListTileのleadingに表示する
              return ListTile(
                leading: CircleAvatar(
                  child: Text(instructorName.substring(0, 1)),
                ),
                title: Text(instructorData['name'] ?? '名前なし'),
                onTap: () {
                  //【TODO解決】詳細画面へ遷移
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) =>
                          InstructorDetailScreen(instructorId: instructorId),
                    ),
                  );
                },
                trailing: IconButton(
                  icon: const Icon(Icons.event_available, color: Colors.blue),
                  tooltip: '可能時間を設定',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => SetAvailabilityScreen(
                          userId: instructorId,
                          userName: instructorName,
                          userType: 'instructor', // ユーザー種別を渡す
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          //【TODO解決】新規登録画面へ遷移
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const AddInstructorScreen(),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
