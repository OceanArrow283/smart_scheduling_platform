import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SubjectSettingsScreen extends StatefulWidget {
  const SubjectSettingsScreen({super.key});

  @override
  State<SubjectSettingsScreen> createState() => _SubjectSettingsScreenState();
}

class _SubjectSettingsScreenState extends State<SubjectSettingsScreen> {
  final CollectionReference _subjectsCollection = FirebaseFirestore.instance
      .collection('subjects');

  Future<void> _showSubjectDialog({DocumentSnapshot? subjectSnapshot}) async {
    final isEditing = subjectSnapshot != null;
    final subjectController = TextEditingController();

    if (isEditing) {
      subjectController.text = subjectSnapshot['name'];
    }

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(isEditing ? '科目を編集' : '新しい科目を追加'),
          content: TextField(
            controller: subjectController,
            decoration: const InputDecoration(hintText: '例: 高校数学ⅠA'),
            autofocus: true,
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('キャンセル'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              child: const Text('保存'),
              onPressed: () async {
                final subjectName = subjectController.text.trim();
                if (subjectName.isEmpty) return;

                try {
                  if (isEditing) {
                    await subjectSnapshot.reference.update({
                      'name': subjectName,
                    });
                  } else {
                    await _subjectsCollection.add({
                      'name': subjectName,
                      'createdAt': FieldValue.serverTimestamp(),
                    });
                  }

                  //【修正点①】awaitの後にダイアログのcontextを使う前にチェック
                  // この場合、Stateのmountedをチェックするのが定石
                  if (!mounted) return;
                  // ignore: use_build_context_synchronously
                  Navigator.of(context).pop();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(
                    this.context,
                  ).showSnackBar(SnackBar(content: Text('エラーが発生しました: $e')));
                }
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _showDeleteConfirmationDialog(
    DocumentReference subjectRef,
  ) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('削除の確認'),
          content: const Text('この科目を削除してもよろしいですか？'),
          actions: <Widget>[
            TextButton(
              child: const Text('キャンセル'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('削除'),
              onPressed: () async {
                try {
                  await subjectRef.delete();

                  //【修正点②】awaitの後にダイアログのcontextを使う前にチェック
                  if (!mounted) return;
                  // ignore: use_build_context_synchronously
                  Navigator.of(context).pop();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(
                    this.context,
                  ).showSnackBar(SnackBar(content: Text('削除中にエラーが発生しました: $e')));
                }
              },
            ),
          ],
        );
      },
    );
  }

  // buildメソッド以下は変更ありません
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('科目設定')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _subjectsCollection
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('エラーが発生しました'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                '科目が登録されていません。\n右下のボタンから追加してください。',
                textAlign: TextAlign.center,
              ),
            );
          }

          final subjects = snapshot.data!.docs;
          return ListView.builder(
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final subject = subjects[index];
              return ListTile(
                title: Text(subject['name']),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () =>
                      _showDeleteConfirmationDialog(subject.reference),
                ),
                onTap: () => _showSubjectDialog(subjectSnapshot: subject),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showSubjectDialog(),
        tooltip: '新しい科目を追加',
        child: const Icon(Icons.add),
      ),
    );
  }
}
