// lib/screens/instructor_subject_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class InstructorSubjectScreen extends StatefulWidget {
  const InstructorSubjectScreen({super.key});

  @override
  State<InstructorSubjectScreen> createState() =>
      _InstructorSubjectScreenState();
}

class _InstructorSubjectScreenState extends State<InstructorSubjectScreen> {
  DocumentSnapshot? _selectedInstructor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedInstructor == null
              ? '講師を選択'
              : '${(_selectedInstructor!.data() as Map<String, dynamic>)['name']}の指導科目',
        ),
      ),
      body: _selectedInstructor == null
          ? _buildInstructorSelectionList()
          : _buildSubjectSelectionForm(),
    );
  }

  // --- 講師選択リスト ---
  Widget _buildInstructorSelectionList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('instructors').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                '指導科目を設定したい講師を選択してください。',
                style: TextStyle(fontSize: 16),
              ),
            ),
            ...snapshot.data!.docs.map((doc) {
              final instructorName =
                  (doc.data() as Map<String, dynamic>)['name'];
              return ListTile(
                leading: const Icon(Icons.person),
                title: Text(instructorName),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  setState(() {
                    _selectedInstructor = doc;
                  });
                },
              );
            }),
          ],
        );
      },
    );
  }

  // --- 科目選択フォーム ---
  Widget _buildSubjectSelectionForm() {
    return Column(
      children: [
        Expanded(child: SubjectSelectionForm(instructor: _selectedInstructor!)),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: TextButton(
            onPressed: () {
              setState(() {
                _selectedInstructor = null;
              });
            },
            child: const Text('<< 講師選択に戻る'),
          ),
        ),
      ],
    );
  }
}

// --- 科目選択部分を管理するウィジェット ---
class SubjectSelectionForm extends StatefulWidget {
  final DocumentSnapshot instructor;
  const SubjectSelectionForm({super.key, required this.instructor});

  @override
  State<SubjectSelectionForm> createState() => _SubjectSelectionFormState();
}

class _SubjectSelectionFormState extends State<SubjectSelectionForm> {
  List<String> _selectedSubjectIds = [];

  @override
  void initState() {
    super.initState();
    final data = widget.instructor.data() as Map<String, dynamic>?;
    if (data != null && data.containsKey('teachableSubjectIds')) {
      _selectedSubjectIds = List<String>.from(data['teachableSubjectIds']);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('subjects')
          .orderBy('createdAt')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          children: [
            Expanded(
              child: ListView(
                children: snapshot.data!.docs.map((subjectDoc) {
                  final subjectName =
                      (subjectDoc.data() as Map<String, dynamic>)['name'];
                  return CheckboxListTile(
                    title: Text(subjectName),
                    value: _selectedSubjectIds.contains(subjectDoc.id),
                    onChanged: (bool? value) {
                      setState(() {
                        if (value == true) {
                          _selectedSubjectIds.add(subjectDoc.id);
                        } else {
                          _selectedSubjectIds.remove(subjectDoc.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                child: const Text('保存する'),
                onPressed: () async {
                  await widget.instructor.reference.update({
                    'teachableSubjectIds': _selectedSubjectIds,
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('指導可能科目を保存しました')),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
