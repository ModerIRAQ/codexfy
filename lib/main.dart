import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'src/services/logging_service.dart';
import 'src/ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (details) {
    return Material(
      color: const Color(0xFF220E13),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'A UI error occurred.\n${details.exceptionAsString()}',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  };
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    Zone.current.handleUncaughtError(
      details.exception,
      details.stack ?? StackTrace.empty,
    );
  };

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    const windowOptions = WindowOptions(
      title: 'codexfy',
      minimumSize: Size(1220, 760),
      size: Size(1480, 900),
      center: true,
    );
    unawaited(
      windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.show();
        await windowManager.focus();
      }),
    );
  }

  runZonedGuarded(
    () => runApp(const ProviderScope(child: CodexfyApp())),
    (error, stackTrace) {
      unawaited(_logUnhandledError(error, stackTrace));
    },
  );
}

Future<void> _logUnhandledError(Object error, StackTrace stackTrace) async {
  final logging = LoggingService();
  try {
    await logging.initialize();
    await logging.logError(
      'Unhandled app error',
      error: error,
      stackTrace: stackTrace,
    );
  } catch (_) {
    stderr.writeln('Unhandled app error: $error');
    stderr.writeln(stackTrace);
  } finally {
    await logging.dispose();
  }
}

class CodexfyApp extends StatelessWidget {
  const CodexfyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3DD6C6);
    const canvas = Color(0xFF060A10);
    const surface = Color(0xFF101722);
    const container = Color(0xFF162031);
    const onSurface = Color(0xFFF2F7FF);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ).copyWith(
          surface: surface,
          surfaceContainerHighest: container,
          onSurface: onSurface,
          outline: const Color(0xFF3A4963),
          outlineVariant: const Color(0xFF263247),
          primary: const Color(0xFF59F0D8),
          onPrimary: const Color(0xFF001A16),
          secondary: const Color(0xFF9FCBFF),
          onSecondary: const Color(0xFF001A38),
          error: const Color(0xFFFF6D79),
        );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'codexfy',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: canvas,
        dividerTheme: DividerThemeData(
          color: scheme.outlineVariant,
          thickness: 1,
          space: 1,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF0C131F),
          foregroundColor: scheme.onSurface,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(margin: EdgeInsets.zero, elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF131D2B),
          border: const OutlineInputBorder(),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: scheme.primary),
          ),
          hintStyle: TextStyle(color: scheme.onSurface.withValues(alpha: 0.72)),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
