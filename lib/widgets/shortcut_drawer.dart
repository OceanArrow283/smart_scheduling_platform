import 'package:flutter/material.dart';
import 'package:smart_scheduling_platform/screens/home_screen.dart';
import 'package:smart_scheduling_platform/screens/master_timetable_screen.dart';
import 'package:smart_scheduling_platform/screens/settings_screen.dart';
import 'package:smart_scheduling_platform/screens/student_chooser_screen.dart';
import 'package:smart_scheduling_platform/screens/instructor_chooser_screen.dart';
import 'package:smart_scheduling_platform/screens/counter_chooser_screen.dart';
import '';

class ShortcutDrawer extends StatelessWidget {
  const ShortcutDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          const DrawerHeader(
            decoration: BoxDecoration(color: Colors.blue),
            child: Text(
              'ショートカット',
              style: TextStyle(color: Colors.white, fontSize: 24),
            ),
          ),
          _buildDrawerItem(
            context: context,
            icon: Icons.home,
            title: 'ホーム',
            // 現在の画面に遷移しないように制御
            targetScreen: const HomeScreen(),
          ),
          _buildDrawerItem(
            context: context,
            icon: Icons.grid_on,
            title: '全体時間割',
            targetScreen: const MasterTimetableScreen(),
          ),
          _buildDrawerItem(
            context: context,
            icon: Icons.person,
            title: '生徒別時間割',
            targetScreen: const StudentChooserScreen(),
          ),
          _buildDrawerItem(
            context: context,
            icon: Icons.school,
            title: '講師別時間割',
            targetScreen: const InstructorChooserScreen(),
          ),
          _buildDrawerItem(
            context: context,
            icon: Icons.pie_chart,
            title: '授業回数レポート',
            targetScreen: const CounterChooserScreen(),
          ),
          const Divider(),
          _buildDrawerItem(
            context: context,
            icon: Icons.settings,
            title: '設定',
            targetScreen: const SettingsScreen(),
          ),
        ],
      ),
    );
  }

  // 画面遷移のためのヘルパーメソッド
  Widget _buildDrawerItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required Widget targetScreen,
  }) {
    // 現在表示されている画面のタイプを取得
    final currentRoute = ModalRoute.of(context);
    bool isCurrentScreen = false;
    if (currentRoute is MaterialPageRoute &&
        currentRoute.builder(context).runtimeType == targetScreen.runtimeType) {
      isCurrentScreen = true;
    }

    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      // すでにその画面にいる場合はタップできないようにする
      onTap: isCurrentScreen
          ? null
          : () {
              Navigator.pop(context); // 最初にドロワーを閉じる
              Navigator.pushReplacement(
                // 現在の画面を置き換える形で遷移
                context,
                MaterialPageRoute(builder: (context) => targetScreen),
              );
            },
      // 現在の画面の項目を少しハイライトする
      selected: isCurrentScreen,
      selectedTileColor: Colors.blue.withOpacity(0.1),
    );
  }
}
