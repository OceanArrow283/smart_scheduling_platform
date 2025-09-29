// lib/screens/school_info_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SchoolInfoScreen extends StatefulWidget {
  const SchoolInfoScreen({super.key});

  @override
  State<SchoolInfoScreen> createState() => _SchoolInfoScreenState();
}

class _SchoolInfoScreenState extends State<SchoolInfoScreen> {
  final CollectionReference _schoolsCollection = FirebaseFirestore.instance
      .collection('schools');

  Future<void> _showSchoolDialog({DocumentSnapshot? schoolSnapshot}) async {
    final isEditing = schoolSnapshot != null;
    final schoolNameController = TextEditingController();

    final patternSnapshot = await FirebaseFirestore.instance
        .collection('annual_calendar_patterns')
        .get();
    final patternItems = patternSnapshot.docs.map((doc) {
      final docData = doc.data();
      return DropdownMenuItem<String>(
        value: doc.id,
        child: Text(docData['patternName'] ?? '名称未設定'),
      );
    }).toList();

    String? selectedPatternId;

    if (isEditing) {
      // --- ここからが修正箇所 ---
      // schoolSnapshot.data()がnullの可能性があるため、安全にキャストする
      final data = schoolSnapshot.data() as Map<String, dynamic>?;

      // dataがnullでないことを確認してから、各値を取り出す
      if (data != null) {
        schoolNameController.text = data['name'] ?? '';
        final existingPatternId = data['annualCalendarPatternId'];
        if (patternItems.any((item) => item.value == existingPatternId)) {
          selectedPatternId = existingPatternId;
        }
      }
      // --- ここまでが修正箇所 ---
    }

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? '校舎を編集' : '新しい校舎を追加'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: schoolNameController,
                      decoration: const InputDecoration(labelText: '校舎名'),
                      autofocus: true,
                      validator: (value) => (value == null || value.isEmpty)
                          ? '校舎名を入力してください'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPatternId,
                      hint: const Text('カレンダーパターンを選択'),
                      items: patternItems,
                      onChanged: (value) {
                        setDialogState(() {
                          selectedPatternId = value;
                        });
                      },
                      validator: (value) =>
                          value == null ? 'パターンを選択してください' : null,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('キャンセル'),
                ),
                ElevatedButton(
                  child: const Text('保存'),
                  onPressed: () async {
                    final schoolName = schoolNameController.text.trim();
                    if (schoolName.isEmpty || selectedPatternId == null) return;

                    final dataToSave = {
                      'name': schoolName,
                      'annualCalendarPatternId': selectedPatternId,
                      'createdAt':
                          isEditing &&
                              (schoolSnapshot.data() as Map).containsKey(
                                'createdAt',
                              )
                          ? schoolSnapshot['createdAt']
                          : FieldValue.serverTimestamp(),
                    };

                    if (isEditing) {
                      await schoolSnapshot.reference.update(dataToSave);
                    } else {
                      await _schoolsCollection.add(dataToSave);
                    }
                    if (mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('校舎の登録・管理')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _schoolsCollection.orderBy('createdAt').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('校舎が登録されていません。'));
          }

          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final school = snapshot.data!.docs[index];
              // --- ここからが修正箇所 ---
              final schoolData = school.data() as Map<String, dynamic>?;

              // データが空のドキュメントは、エラーメッセージ付きで表示する
              if (schoolData == null) {
                return const ListTile(
                  leading: Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.orange,
                  ),
                  title: Text('（不正なデータ）'),
                  subtitle: Text('このドキュメントは空です。'),
                );
              }
              // --- ここまでが修正箇所 ---

              return ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(schoolData['name'] ?? '名前なし'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => school.reference.delete(),
                ),
                onTap: () => _showSchoolDialog(schoolSnapshot: school),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showSchoolDialog(),
        tooltip: '新しい校舎を追加',
        child: const Icon(Icons.add),
      ),
    );
  }
}
