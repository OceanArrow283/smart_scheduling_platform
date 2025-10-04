// lib/screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:ui'; // すりガラス効果(ImageFilter)のために必要です
import 'dart:math';

// 各画面のインポート（変更なし）
import 'attendance_screen.dart';
import 'course_application_screen.dart';
import 'regular_lesson_screen.dart';
import 'student_list_screen.dart';
import 'timetable_screen.dart';
import 'settings_screen.dart';
import 'instructor_list_screen.dart';
import 'add_lesson_screen.dart';
import 'calendar_pattern_list_screen.dart';
import 'unassigned_lessons_screen.dart';
import 'course_periods_screen.dart';
import 'application_list_screen.dart';
import 'absent_lessons_screen.dart';
import 'student_chooser_screen.dart';
import 'instructor_chooser_screen.dart';
import 'master_timetable_screen.dart';
import 'report_list_screen.dart';
import 'package:smart_scheduling_platform/screens/counter_chooser_screen.dart'; // ★ 追加
import 'package:smart_scheduling_platform/widgets/shortcut_drawer.dart'; // ★ 1. これを追加

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final buttons = [
      _MenuItem("生徒別時間割", Icons.person, const StudentChooserScreen()),
      _MenuItem("講師別時間割", Icons.school, const InstructorChooserScreen()),
      _MenuItem("全体時間割", Icons.grid_view, const MasterTimetableScreen()),
      _MenuItem("時間割ボード", Icons.table_chart, const TimetableScreen()),
      _MenuItem("授業登録", Icons.add_box, const AddLessonScreen()),
      _MenuItem("生徒管理", Icons.people, const StudentListScreen()),
      _MenuItem("講師管理", Icons.badge, const InstructorListScreen()),
      _MenuItem("設定", Icons.settings, const SettingsScreen()),
      _MenuItem(
        "カレンダー設定",
        Icons.calendar_today,
        const CalendarPatternListScreen(),
      ),
      _MenuItem("通常授業設定", Icons.repeat, const RegularLessonScreen()),
      _MenuItem("出欠登録", Icons.checklist, const AttendanceScreen()),
      _MenuItem("欠席・振替", Icons.event_busy, const AbsentLessonsScreen()),
      _MenuItem("未配置", Icons.pending_actions, const UnassignedLessonsScreen()),
      _MenuItem("講習申込", Icons.assignment, const CourseApplicationScreen()),
      _MenuItem("講習期間", Icons.date_range, const CoursePeriodsScreen()),
      _MenuItem("申込管理", Icons.rule, const ApplicationListScreen()),
      _MenuItem("稼働率レポート", Icons.bar_chart, const ReportListScreen()),
      _MenuItem("授業集計", Icons.calculate, const CounterChooserScreen()), // ★ 追加
    ];

    final screenWidth = MediaQuery.of(context).size.width;
    final crossAxisCount = max(2, min((screenWidth / 160).floor(), 5));

    return Scaffold(
      // 背景を真っ黒にして、オーロラ風の背景が映えるようにします
      backgroundColor: Colors.black,
      // AppBarも背景に溶け込むようにします
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          "Smart Scheduling Platform",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            shadows: [
              Shadow(
                blurRadius: 2.0,
                color: Colors.black38,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
        backgroundColor: Colors.transparent, // AppBarを透明に
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'ログアウト',
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      drawer: const ShortcutDrawer(), // ★ 2. これを追加
      body: Stack(
        children: [
          // オーロラ風の動的な背景を一番下に配置
          const _AuroraBackground(),
          // メインのGridView
          GridView.builder(
            padding: const EdgeInsets.fromLTRB(
              16,
              112,
              16,
              16,
            ), // AppBarの高さ分、上を空ける
            itemCount: buttons.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemBuilder: (context, index) {
              final item = buttons[index];
              return _MenuCard(item: item);
            },
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  final String title;
  final IconData icon;
  final Widget screen;
  _MenuItem(this.title, this.icon, this.screen);
}

// こちらが新しくなった「すりガラス風」メニューカードです
class _MenuCard extends StatelessWidget {
  final _MenuItem item;
  const _MenuCard({required this.item});

  @override
  Widget build(BuildContext context) {
    // ClipRRectで角丸の外にはみ出さないようにします
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      // これが「すりガラス」効果の本体です
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          decoration: BoxDecoration(
            // ガラスの色と透明度
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            // ガラスのフチを少し光らせるためのボーダー
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
              width: 1.5,
            ),
          ),
          child: InkWell(
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (context) => item.screen));
            },
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.icon, size: 40, color: Colors.white.withOpacity(0.9)),
                const SizedBox(height: 12),
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white.withOpacity(0.9),
                    shadows: const [
                      Shadow(
                        blurRadius: 2.0,
                        color: Colors.black45,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// オーロラのような背景を描画するウィジェット
class _AuroraBackground extends StatelessWidget {
  const _AuroraBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -100,
          left: -150,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color.fromARGB(255, 255, 221, 0).withOpacity(0.4),
            ),
          ),
        ),
        Positioned(
          bottom: -150,
          right: -200,
          child: Container(
            width: 450,
            height: 450,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color.fromARGB(255, 33, 243, 240).withOpacity(0.4),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          left: -100,
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.teal.withOpacity(0.4),
            ),
          ),
        ),
        // 全体にブラーをかけて色を滑らかに混ぜ合わせる
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
          child: Container(color: const Color.fromARGB(59, 0, 4, 8)),
        ),
      ],
    );
  }
}
