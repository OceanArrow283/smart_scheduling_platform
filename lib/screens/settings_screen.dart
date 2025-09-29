import 'package:flutter/material.dart';
import 'school_info_screen.dart';
import 'subject_settings_screen.dart';
import 'timeslot_settings_screen.dart';
import 'grade_settings_screen.dart'; // ★この行を追加
// 他にも設定画面があればここに追加します
import 'instructor_subject_screen.dart'; // ★この行を追加

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('各種設定')),
      body: ListView(
        children: <Widget>[
          _buildSettingsTile(
            context: context,
            icon: Icons.school,
            title: '教室情報設定',
            subtitle: '教室名、を設定します',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SchoolInfoScreen(),
                ),
              );
            },
          ),
          // --- ★ここからが追加部分 ---
          _buildSettingsTile(
            context: context,
            icon: Icons.stairs,
            title: '学年設定',
            subtitle: '生徒の学年の選択肢を管理します',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const GradeSettingsScreen(),
                ),
              );
            },
          ),

          // --- ★ここまで ---
          _buildSettingsTile(
            context: context,
            icon: Icons.book,
            title: '科目設定',
            subtitle: '指導可能な科目を管理します',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SubjectSettingsScreen(),
                ),
              );
            },
          ),

          // --- ★ここからが追加部分 ---
          _buildSettingsTile(
            context: context,
            icon: Icons.rule_folder,
            title: '講師の指導可能科目設定',
            subtitle: '講師ごとに指導できる科目を設定します',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const InstructorSubjectScreen(),
                ),
              );
            },
          ),
          // --- ★ここまで ---
          _buildSettingsTile(
            context: context,
            icon: Icons.access_time,
            title: '時間帯設定',
            subtitle: '授業の時間割（コマ）を設定します',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TimeslotSettingsScreen(),
                ),
              );
            },
          ),

          const Divider(),
          // 他の設定項目もここに追加できます
        ],
      ),
    );
  }

  // 設定項目のタイルを生成するヘルパーメソッド
  Widget _buildSettingsTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
