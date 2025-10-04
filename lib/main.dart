import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_scheduling_platform/screens/login_screen.dart';
import 'package:intl/date_symbol_data_local.dart'; // ★ 1. この行を追加
import 'package:timezone/data/latest.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart'; // ★ 2. Google Fontsをインポート
import 'screens/home_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart'; // ★ 1. これを追加

// アプリのメイン関数
void main() async {
  // --- ★ 3. 起動シーケンスを、この正しい順番に修正 ---
  WidgetsFlutterBinding.ensureInitialized();
  // 国際化対応（日付のフォーマットなど）を初期化
  await initializeDateFormatting('ja_JP');
  // タイムゾーンデータを初期化（これが最も重要）
  tz.initializeTimeZones();

  if (kIsWeb) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyANbp6DWFKMBzSSFFhqE7TYNtCz_Ukdanw",
        authDomain: "smart-scheduling-platform.firebaseapp.com",
        projectId: "smart-scheduling-platform",
        storageBucket: "smart-scheduling-platform.appspot.com",
        messagingSenderId: "628491068646",
        appId: "1:628491068646:android:3a0dd9a3c0f56bf202c727",
      ),
    );
  } else {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  runApp(const ProviderScope(child: MyApp()));
}

class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'AIzaSyANbp6DWFKMBzSSFFhqE7TYNtCz_Ukdanw',
    appId: '1:628491068646:web:af55a64c03c2c09802c727',
    messagingSenderId: '628491068646',
    projectId: 'smart-scheduling-platform',
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Scheduling Platform',
      // --- ▼▼▼ ここから下のブロックを追記 ▼▼▼ ---
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ja', 'JP')],
      // --- ▲▲▲ ここまで ▲▲▲ ---
      theme: ThemeData(
        primarySwatch: Colors.blue,
        // 日本語表示が美しくなるNoto Sans JPフォントを適用
        textTheme: GoogleFonts.notoSansJpTextTheme(Theme.of(context).textTheme),
      ),
      home: const AuthWrapper(),
    );
  }
}

// 認証状態に応じて表示を切り替えるラッパー
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.active) {
          if (snapshot.hasData) {
            return const HomeScreen(); // ログイン済みならホームへ
          }
          return const LoginScreen(); // 未ログインならログイン画面へ
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
