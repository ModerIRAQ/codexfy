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
          color: const Color(0xFF1A0A10),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'A UI error occurred.\n${details.exceptionAsString()}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFF5C6E)),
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
          size: Size(1520, 920),
          center: true,
          titleBarStyle: TitleBarStyle.hidden,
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

// ─────────────────────────────────────────────────────────────────────────────
// Palette constants — shared across theme and UI components
// ─────────────────────────────────────────────────────────────────────────────

class CodexfyPalette {
  CodexfyPalette._();

  // Surfaces
  static const canvas = Color(0xFF05080E);
  static const surface = Color(0xFF0C1220);
  static const surfaceContainer = Color(0xFF131D2E);
  static const surfaceHighlight = Color(0xFF1A2740);
  static const surfaceHover = Color(0xFF1F3050);

  // Borders
  static const border = Color(0xFF1E2E45);
  static const borderEmphasis = Color(0xFF2A3D5A);
  static const borderFocus = Color(0xFF3ECFB8);

  // Accent
  static const primary = Color(0xFF3ECFB8);
  static const primaryBright = Color(0xFF4AE8D0);
  static const primaryMuted = Color(0xFF2AA08E);
  static const primaryGhost = Color(0x183ECFB8);

  // Secondary
  static const secondary = Color(0xFF7EB4F5);
  static const secondaryGhost = Color(0x187EB4F5);

  // Semantic
  static const amber = Color(0xFFF5C842);
  static const amberGhost = Color(0x18F5C842);
  static const rose = Color(0xFFFF5C6E);
  static const roseGhost = Color(0x18FF5C6E);
  static const green = Color(0xFF43D97A);
  static const greenGhost = Color(0x1843D97A);
  static const toolBlue = Color(0xFF6BA0F0);
  static const diffOrange = Color(0xFFFF9E68);

  // Text
  static const textPrimary = Color(0xFFF0F4FA);
  static const textSecondary = Color(0xFFB0BDD0);
  static const textMuted = Color(0xFF6E84A3);
}

class CodexfyApp extends StatelessWidget {
  const CodexfyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const isDesktop = true;
    const controlRadius = 8.0;
    const controlMinHeight = 34.0;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: CodexfyPalette.primary,
          brightness: Brightness.dark,
        ).copyWith(
          surface: CodexfyPalette.surface,
          surfaceContainerHighest: CodexfyPalette.surfaceContainer,
          onSurface: CodexfyPalette.textPrimary,
          outline: CodexfyPalette.textMuted,
          outlineVariant: CodexfyPalette.border,
          primary: CodexfyPalette.primary,
          onPrimary: const Color(0xFF001A16),
          primaryContainer: CodexfyPalette.primaryGhost,
          secondary: CodexfyPalette.secondary,
          onSecondary: const Color(0xFF001A38),
          secondaryContainer: CodexfyPalette.secondaryGhost,
          error: CodexfyPalette.rose,
          errorContainer: CodexfyPalette.roseGhost,
        );

    // Typography — system fonts optimized for Windows desktop
    final baseTextTheme =
        Typography.material2021(
          platform: TargetPlatform.windows,
          colorScheme: scheme,
        ).white.apply(
          fontFamily: 'Segoe UI Variable',
          fontFamilyFallback: const ['Segoe UI', 'Roboto'],
          displayColor: CodexfyPalette.textPrimary,
          bodyColor: CodexfyPalette.textPrimary,
        );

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
        visualDensity: const VisualDensity(horizontal: -1.5, vertical: -1.5),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        colorScheme: scheme,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: CodexfyPalette.canvas,

        // ── Typography ──
        textTheme: baseTextTheme.copyWith(
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            height: 1.25,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            height: 1.3,
          ),
          titleSmall: baseTextTheme.titleSmall?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
          ),
          labelLarge: baseTextTheme.labelLarge?.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
          labelMedium: baseTextTheme.labelMedium?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.4,
          ),
          labelSmall: baseTextTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
          bodyLarge: baseTextTheme.bodyLarge?.copyWith(
            fontSize: 13.5,
            height: 1.55,
            letterSpacing: 0.1,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            fontSize: 12.5,
            height: 1.45,
            letterSpacing: 0.05,
          ),
          bodySmall: baseTextTheme.bodySmall?.copyWith(
            fontSize: 11,
            height: 1.35,
            color: CodexfyPalette.textSecondary,
            letterSpacing: 0.1,
          ),
        ),

        // ── Divider ──
        dividerTheme: const DividerThemeData(
          color: CodexfyPalette.border,
          thickness: 1,
          space: 1,
        ),

        // ── AppBar (fallback — custom title bar used instead) ──
        appBarTheme: AppBarTheme(
          backgroundColor: CodexfyPalette.canvas,
          foregroundColor: CodexfyPalette.textPrimary,
          titleTextStyle: baseTextTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: CodexfyPalette.primary,
          ),
          toolbarHeight: 0,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),

        // ── Card ──
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: CodexfyPalette.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: CodexfyPalette.border),
          ),
        ),

        // ── Inputs ──
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: CodexfyPalette.surfaceContainer,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: const BorderSide(color: CodexfyPalette.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: const BorderSide(color: CodexfyPalette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: const BorderSide(
              color: CodexfyPalette.borderFocus,
              width: 1.5,
            ),
          ),
          labelStyle: const TextStyle(
            color: CodexfyPalette.textSecondary,
            fontWeight: FontWeight.w500,
            fontSize: 12,
          ),
          hintStyle: TextStyle(
            color: CodexfyPalette.textMuted.withValues(alpha: 0.8),
            fontSize: 12,
          ),
        ),

        // ── Buttons ──
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, controlMinHeight),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
            textStyle: baseTextTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, controlMinHeight),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
            side: const BorderSide(color: CodexfyPalette.borderEmphasis),
            textStyle: baseTextTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            textStyle: baseTextTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),

        // ── TabBar ──
        tabBarTheme: TabBarThemeData(
          indicator: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: CodexfyPalette.primaryGhost,
            border: Border.all(
              color: CodexfyPalette.primary.withValues(alpha: 0.4),
            ),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          labelColor: CodexfyPalette.primary,
          unselectedLabelColor: CodexfyPalette.textMuted,
          labelStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
          unselectedLabelStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
            letterSpacing: 0.3,
          ),
          dividerColor: Colors.transparent,
          overlayColor: WidgetStateProperty.all(CodexfyPalette.primaryGhost),
          labelPadding: const EdgeInsets.symmetric(horizontal: 16),
        ),

        // ── Chips ──
        chipTheme: ChipThemeData(
          backgroundColor: CodexfyPalette.surfaceContainer,
          side: const BorderSide(color: CodexfyPalette.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          labelStyle: baseTextTheme.labelMedium?.copyWith(
            color: CodexfyPalette.textSecondary,
          ),
          selectedColor: CodexfyPalette.primaryGhost,
          checkmarkColor: CodexfyPalette.primary,
        ),

        // ── Switch ──
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CodexfyPalette.primary;
            }
            return CodexfyPalette.textMuted;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CodexfyPalette.primaryGhost;
            }
            return CodexfyPalette.surfaceHighlight;
          }),
          trackOutlineColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CodexfyPalette.primary.withValues(alpha: 0.3);
            }
            return CodexfyPalette.border;
          }),
        ),

        // ── PopupMenu ──
        popupMenuTheme: PopupMenuThemeData(
          color: CodexfyPalette.surfaceContainer,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: CodexfyPalette.border),
          ),
          textStyle: baseTextTheme.bodyMedium,
        ),

        // ── Dialog ──
        dialogTheme: DialogThemeData(
          backgroundColor: CodexfyPalette.surface,
          elevation: 16,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: CodexfyPalette.border),
          ),
          titleTextStyle: baseTextTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),

        // ── Tooltip ──
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: CodexfyPalette.surfaceHighlight,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: CodexfyPalette.border),
          ),
          textStyle: baseTextTheme.bodySmall?.copyWith(
            color: CodexfyPalette.textPrimary,
          ),
          waitDuration: const Duration(milliseconds: 400),
        ),

        // ── ScrollBar ──
        scrollbarTheme: ScrollbarThemeData(
          thumbColor: WidgetStateProperty.all(CodexfyPalette.borderEmphasis),
          trackColor: WidgetStateProperty.all(Colors.transparent),
          radius: const Radius.circular(4),
          thickness: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered)) {
              return 6.0;
            }
            return 4.0;
          }),
        ),

        // ── ExpansionTile ──
        expansionTileTheme: const ExpansionTileThemeData(
          collapsedIconColor: CodexfyPalette.textMuted,
          iconColor: CodexfyPalette.primary,
          tilePadding: EdgeInsets.symmetric(horizontal: 8),
        ),

        // ── ListTile ──
        listTileTheme: const ListTileThemeData(
          dense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12),
          minVerticalPadding: 4,
          visualDensity: VisualDensity(horizontal: -1, vertical: -1),
        ),

        // ── DropdownMenu ──
        dropdownMenuTheme: DropdownMenuThemeData(
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: CodexfyPalette.surfaceContainer,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(controlRadius),
              borderSide: const BorderSide(color: CodexfyPalette.border),
            ),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

bool get _isDesktopPlatform =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;
