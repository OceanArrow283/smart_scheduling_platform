import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TimeslotSettingsScreen extends StatefulWidget {
  const TimeslotSettingsScreen({super.key});

  @override
  State<TimeslotSettingsScreen> createState() => _TimeslotSettingsScreenState();
}

class _TimeslotSettingsScreenState extends State<TimeslotSettingsScreen> {
  final CollectionReference _timeslotsCollection = FirebaseFirestore.instance
      .collection('timeslots');

  Future<void> _showTimeslotDialog({DocumentSnapshot? timeslotSnapshot}) async {
    final isEditing = timeslotSnapshot != null;

    final nameController = TextEditingController();
    final orderController = TextEditingController();
    TimeOfDay? startTime;
    TimeOfDay? endTime;

    if (isEditing) {
      nameController.text = timeslotSnapshot['name'];
      orderController.text = timeslotSnapshot['orderIndex'].toString();
      startTime = _parseTime(timeslotSnapshot['startTime']);
      endTime = _parseTime(timeslotSnapshot['endTime']);
    }

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? '時間帯を編集' : '新しい時間帯を追加'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: '名称',
                        hintText: '例: 1限',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: orderController,
                      decoration: const InputDecoration(
                        labelText: '表示順',
                        hintText: '例: 1 (数字が小さい順に表示)',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        //【修正点①】 Nullチェック演算子 '!' を追加
                        Text(
                          startTime == null
                              ? '開始時刻'
                              : startTime!.format(context),
                        ),
                        ElevatedButton(
                          child: const Text('選択'),
                          onPressed: () async {
                            final pickedTime = await showTimePicker(
                              context: context,
                              initialTime: startTime ?? TimeOfDay.now(),
                            );
                            if (pickedTime != null) {
                              setDialogState(() {
                                startTime = pickedTime;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        //【修正点②】 Nullチェック演算子 '!' を追加
                        Text(
                          endTime == null ? '終了時刻' : endTime!.format(context),
                        ),
                        ElevatedButton(
                          child: const Text('選択'),
                          onPressed: () async {
                            final pickedTime = await showTimePicker(
                              context: context,
                              initialTime: endTime ?? TimeOfDay.now(),
                            );
                            if (pickedTime != null) {
                              setDialogState(() {
                                endTime = pickedTime;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: const Text('キャンセル'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  child: const Text('保存'),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final orderIndex = int.tryParse(
                      orderController.text.trim(),
                    );

                    if (name.isEmpty ||
                        orderIndex == null ||
                        startTime == null ||
                        endTime == null) {
                      if (mounted) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(content: Text('すべての項目を正しく入力してください')),
                        );
                      }
                      return;
                    }

                    final data = {
                      'name': name,
                      'orderIndex': orderIndex,
                      'startTime': _formatTime(startTime!),
                      'endTime': _formatTime(endTime!),
                    };

                    try {
                      if (isEditing) {
                        await timeslotSnapshot.reference.update(data);
                      } else {
                        await _timeslotsCollection.add(data);
                      }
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
      },
    );
  }

  // 以下、変更なし
  TimeOfDay _parseTime(String timeStr) {
    final parts = timeStr.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _showDeleteConfirmationDialog(
    DocumentReference timeslotRef,
  ) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('削除の確認'),
          content: const Text('この時間帯を削除してもよろしいですか？'),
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
                  await timeslotRef.delete();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('時間帯設定')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _timeslotsCollection.orderBy('orderIndex').snapshots(),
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
                '時間帯が登録されていません。\n右下のボタンから追加してください。',
                textAlign: TextAlign.center,
              ),
            );
          }

          final timeslots = snapshot.data!.docs;
          return ListView.builder(
            itemCount: timeslots.length,
            itemBuilder: (context, index) {
              final timeslot = timeslots[index];
              final data = timeslot.data() as Map<String, dynamic>;
              return ListTile(
                leading: CircleAvatar(
                  child: Text(data['orderIndex'].toString()),
                ),
                title: Text(data['name']),
                subtitle: Text('${data['startTime']} - ${data['endTime']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () =>
                      _showDeleteConfirmationDialog(timeslot.reference),
                ),
                onTap: () => _showTimeslotDialog(timeslotSnapshot: timeslot),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showTimeslotDialog(),
        tooltip: '新しい時間帯を追加',
        child: const Icon(Icons.add),
      ),
    );
  }
}
