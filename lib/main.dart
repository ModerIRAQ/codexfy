import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'src/ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    const windowOptions = WindowOptions(
      title: 'Codex Desktop',
      minimumSize: Size(1220, 760),
      size: Size(1480, 900),
      center: true,
    );
    unawaited(windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    }));
  }

  runApp(const ProviderScope(child: CodexDesktopApp()));
}

class CodexDesktopApp extends StatelessWidget {
  const CodexDesktopApp({super.key});

  @override
  Widget build(BuildContext context) {
    const deepSlate = Color(0xFF1E2C39);
    const paleBlue = Color(0xFFE5ECF3);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Codex Desktop',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: deepSlate,
          brightness: Brightness.light,
        ).copyWith(surface: paleBlue),
        scaffoldBackgroundColor: const Color(0xFFF4F7FA),
        cardTheme: const CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0.5,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
