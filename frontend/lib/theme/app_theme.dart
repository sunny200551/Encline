import 'package:flutter/material.dart';
import 'encline_tokens.dart';

class AppTheme {
  static Color primaryFor(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    switch (accent) {
      case EnclineAccent.cobalt:
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
      case EnclineAccent.teal:
        return isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
      case EnclineAccent.graphite:
        return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);
    }
  }

  static Color _onPrimaryFor(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    if (isDark) {
      return const Color(0xFF08101A);
    }
    return Colors.white;
  }

  static Color _secondaryFor(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    switch (accent) {
      case EnclineAccent.cobalt:
        return isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);
      case EnclineAccent.teal:
        return isDark ? const Color(0xFF5EEAD4) : const Color(0xFF115E59);
      case EnclineAccent.graphite:
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    }
  }

  static ThemeData build(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    final tokens = isDark ? EnclineTokens.dark : EnclineTokens.light;
    final primary = primaryFor(brightness, accent);
    final onPrimary = _onPrimaryFor(brightness, accent);
    final secondary = _secondaryFor(brightness, accent);
    final background =
        isDark ? const Color(0xFF0B0F14) : const Color(0xFFF5F7FA);
    final surface = isDark ? const Color(0xFF121821) : const Color(0xFFFFFFFF);
    final error = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
    final onError = isDark ? const Color(0xFF1F0808) : Colors.white;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer:
          isDark ? primary.withValues(alpha: 0.16) : primary.withValues(alpha: 0.1),
      onPrimaryContainer: tokens.textPrimary,
      secondary: secondary,
      onSecondary: onPrimary,
      secondaryContainer: tokens.surfaceElevated,
      onSecondaryContainer: tokens.textPrimary,
      error: error,
      onError: onError,
      errorContainer: tokens.keyMismatchBg,
      onErrorContainer: tokens.keyMismatch,
      surface: surface,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      surfaceContainerLowest: background,
      surfaceContainerLow: tokens.surfaceSubtle,
      surfaceContainer: surface,
      surfaceContainerHigh: tokens.surfaceElevated,
      surfaceContainerHighest: tokens.surfaceElevated,
      outline: tokens.borderSubtle,
      outlineVariant: tokens.borderStrong,
    );

    final baseTextTheme = TextTheme(
      headlineLarge: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: tokens.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: tokens.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: tokens.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 15,
        height: 1.45,
        color: tokens.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 13.5,
        height: 1.45,
        color: tokens.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
      labelMedium: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: tokens.textSecondary,
      ),
      bodySmall: TextStyle(
        fontFamily: 'EnclineSans',
        fontSize: 12,
        height: 1.35,
        color: tokens.textMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'EnclineSans',
      scaffoldBackgroundColor: background,
      colorScheme: colorScheme,
      textTheme: baseTextTheme,
      extensions: [tokens],
      dividerColor: tokens.borderSubtle,
      dividerTheme: DividerThemeData(
        color: tokens.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: baseTextTheme.titleLarge,
        shape: Border(bottom: BorderSide(color: tokens.borderSubtle, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          shape: WidgetStateProperty.resolveWith((states) {
            final focused = states.contains(WidgetState.focused);
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusSm),
              side: focused
                  ? BorderSide(color: primary, width: 2)
                  : BorderSide.none,
            );
          }),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return primary.withValues(alpha: 0.14);
            }
            return null;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          shape: WidgetStateProperty.resolveWith((states) {
            final focused = states.contains(WidgetState.focused);
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusSm),
              side: focused
                  ? BorderSide(color: primary, width: 2)
                  : BorderSide.none,
            );
          }),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: primary, width: 2);
            }
            return BorderSide(color: tokens.borderStrong, width: 1);
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          backgroundColor: WidgetStatePropertyAll(primary),
          foregroundColor: WidgetStatePropertyAll(onPrimary),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: tokens.textPrimary, width: 2);
            }
            return BorderSide.none;
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: error, width: 2),
        ),
        labelStyle: TextStyle(color: tokens.textSecondary),
        hintStyle: TextStyle(color: tokens.textMuted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        height: 68,
        indicatorColor: primary.withValues(alpha: 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : tokens.textSecondary,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: 'EnclineSans',
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : tokens.textSecondary,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(tokens.radiusLg),
          ),
          side: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: tokens.surfaceElevated,
        contentTextStyle: TextStyle(
          fontFamily: 'EnclineSans',
          color: tokens.textPrimary,
          fontSize: 13.5,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          side: BorderSide(color: tokens.borderStrong, width: 1),
        ),
      ),
    );
  }
}
