import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'src/services/logging_service.dart';
import 'src/ui/home_screen.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    () async {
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

      if (_isDesktopPlatform) {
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

      runApp(const ProviderScope(child: CodexfyApp()));
    },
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
    final isDesktop = _isDesktopPlatform;
    final controlRadius = isDesktop ? 10.0 : 12.0;
    final controlMinHeight = isDesktop ? 38.0 : 44.0;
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
    final baseTextTheme =
        Typography.material2021(
          platform: TargetPlatform.windows,
          colorScheme: scheme,
        ).white.apply(
          fontFamily: 'Segoe UI',
          displayColor: scheme.onSurface,
          bodyColor: scheme.onSurface,
        );
    final textTheme = baseTextTheme;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'codexfy',
      builder: (context, child) {
        if (!isDesktop || child == null) {
          return child ?? const SizedBox.shrink();
        }
        final mediaQuery = MediaQuery.of(context);
        final systemScale = mediaQuery.textScaler.scale(1.0);
        final normalizedScale = systemScale.clamp(0.85, 1.0).toDouble();
        if ((normalizedScale - systemScale).abs() < 0.001) {
          return child;
        }
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(normalizedScale),
          ),
          child: child,
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        visualDensity: isDesktop
            ? const VisualDensity(horizontal: -1, vertical: -1)
            : VisualDensity.standard,
        materialTapTargetSize: isDesktop
            ? MaterialTapTargetSize.shrinkWrap
            : MaterialTapTargetSize.padded,
        colorScheme: scheme,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: canvas,
        textTheme: textTheme.copyWith(
          titleLarge: textTheme.titleLarge?.copyWith(
            fontSize: isDesktop ? 21 : 24,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
          titleMedium: textTheme.titleMedium?.copyWith(
            fontSize: isDesktop ? 16.5 : 18,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
          labelLarge: textTheme.labelLarge?.copyWith(
            fontSize: isDesktop ? 13 : 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          bodyLarge: textTheme.bodyLarge?.copyWith(
            fontSize: isDesktop ? 14 : 15,
            height: 1.45,
          ),
          bodyMedium: textTheme.bodyMedium?.copyWith(
            fontSize: isDesktop ? 12.5 : 13.5,
            height: 1.4,
          ),
          bodySmall: textTheme.bodySmall?.copyWith(
            fontSize: isDesktop ? 11.5 : 12.5,
            height: 1.3,
            color: scheme.onSurface.withValues(alpha: 0.76),
          ),
        ),
        dividerTheme: DividerThemeData(
          color: scheme.outlineVariant,
          thickness: 1,
          space: 1,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF090F19),
          foregroundColor: scheme.onSurface,
          titleTextStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          toolbarHeight: isDesktop ? 52 : 56,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: const Color(0xFF0E1623),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF111B2A),
          isDense: isDesktop,
          contentPadding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 12 : 14,
            vertical: isDesktop ? 10 : 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: BorderSide(color: scheme.primary),
          ),
          labelStyle: TextStyle(
            color: scheme.onSurface.withValues(alpha: 0.86),
            fontWeight: FontWeight.w600,
          ),
          hintStyle: TextStyle(color: scheme.onSurface.withValues(alpha: 0.72)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: Size(0, controlMinHeight),
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 14 : 16,
              vertical: isDesktop ? 8 : 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
            textStyle: textTheme.labelLarge,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: Size(0, controlMinHeight),
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 14 : 16,
              vertical: isDesktop ? 8 : 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
            side: BorderSide(color: scheme.outline),
            textStyle: textTheme.labelLarge,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(textStyle: textTheme.labelLarge),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

bool get _isDesktopPlatform =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;
