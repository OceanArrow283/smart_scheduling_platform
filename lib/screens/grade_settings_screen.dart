// lib/screens/grade_settings_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GradeSettingsScreen extends StatefulWidget {
  const GradeSettingsScreen({super.key});

  @override
  State<GradeSettingsScreen> createState() => _GradeSettingsScreenState();
}

class _GradeSettingsScreenState extends State<GradeSettingsScreen> {
  final CollectionReference _gradesCollection = FirebaseFirestore.instance
      .collection('grades');

  // 学年を追加または編集するためのダイアログ
  Future<void> _showGradeDialog({DocumentSnapshot? gradeSnapshot}) async {
    final isEditing = gradeSnapshot != null;
    final nameController = TextEditingController();
    final orderController = TextEditingController();

    if (isEditing) {
      final data = gradeSnapshot.data() as Map<String, dynamic>;
      nameController.text = data['name'];
      orderController.text = data['orderIndex'].toString();
    }

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEditing ? '学年を編集' : '新しい学年を追加'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: '学年名',
                hintText: '例: 中学1年生',
              ),
              autofocus: true,
            ),
            TextField(
              controller: orderController,
              decoration: const InputDecoration(
                labelText: '表示順',
                hintText: '数字が小さい順に表示されます',
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('キャンセル'),
          ),
          ElevatedButton(
            child: const Text('保存'),
            onPressed: () async {
              final name = nameController.text.trim();
              final orderIndex = int.tryParse(orderController.text.trim());

              if (name.isEmpty || orderIndex == null) return;

              final data = {
                'name': name,
                'orderIndex': orderIndex,
                'createdAt': isEditing
                    ? gradeSnapshot['createdAt']
                    : FieldValue.serverTimestamp(),
              };

              if (isEditing) {
                await gradeSnapshot.reference.update(data);
              } else {
                await _gradesCollection.add(data);
              }
              if (mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学年設定')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _gradesCollection.orderBy('orderIndex').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('学年が登録されていません。'));
          }

          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final grade = snapshot.data!.docs[index];
              final data = grade.data() as Map<String, dynamic>;
              return ListTile(
                title: Text(data['name']),
                subtitle: Text('表示順: ${data['orderIndex']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => grade.reference.delete(),
                ),
                onTap: () => _showGradeDialog(gradeSnapshot: grade),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showGradeDialog(),
        tooltip: '新しい学年を追加',
        child: const Icon(Icons.add),
      ),
    );
  }
}
