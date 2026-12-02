import 'package:flutter/material.dart';
import 'encline_tokens.dart';

class AppTheme {
  static Color primaryFor(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    switch (accent) {
      case EnclineAccent.cobalt:
        return isDark ? const Color(0xFF2F6BFF) : const Color(0xFF1D4ED8);
      case EnclineAccent.teal:
        return const Color(0xFF14B8A6);
      case EnclineAccent.graphite:
        return isDark ? const Color(0xFFE5E5E5) : const Color(0xFF18181B);
    }
  }

  static Color _onPrimaryFor(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    switch (accent) {
      case EnclineAccent.cobalt:
        return Colors.white;
      case EnclineAccent.teal:
        return Colors.black;
      case EnclineAccent.graphite:
        return isDark ? Colors.black : Colors.white;
    }
  }

  static Color _accentTextFor(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    switch (accent) {
      case EnclineAccent.cobalt:
        return isDark ? const Color(0xFF6C9BFF) : const Color(0xFF1D4ED8);
      case EnclineAccent.teal:
        return isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
      case EnclineAccent.graphite:
        return isDark ? const Color(0xFFE5E5E5) : const Color(0xFF18181B);
    }
  }

  static ThemeData build(Brightness brightness, EnclineAccent accent) {
    final isDark = brightness == Brightness.dark;
    final accentText = _accentTextFor(brightness, accent);
    final tokens = isDark
        ? EnclineTokens.darkFor(accentText)
        : EnclineTokens.lightFor(accentText);

    final primary = primaryFor(brightness, accent);
    final onPrimary = _onPrimaryFor(brightness, accent);
    final error = tokens.keyMismatch;
    final onError = isDark ? Colors.black : Colors.white;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primary.withValues(alpha: 0.12),
      onPrimaryContainer: tokens.accentText,
      secondary: tokens.accentText,
      onSecondary: onPrimary,
      secondaryContainer: tokens.surface2,
      onSecondaryContainer: tokens.text1,
      error: error,
      onError: onError,
      errorContainer: tokens.keyMismatchBg,
      onErrorContainer: tokens.keyMismatch,
      surface: tokens.surface1,
      onSurface: tokens.text1,
      onSurfaceVariant: tokens.text2,
      surfaceContainerLowest: tokens.bg,
      surfaceContainerLow: tokens.surface1,
      surfaceContainer: tokens.surface1,
      surfaceContainerHigh: tokens.surface2,
      surfaceContainerHighest: tokens.surface3,
      outline: tokens.border,
      outlineVariant: tokens.borderStrong,
    );

    final baseTextTheme = TextTheme(
      displayLarge: tokens.displayStyle(),
      headlineLarge: tokens.displayStyle(),
      headlineMedium: tokens.displayStyle().copyWith(fontSize: 22),
      titleLarge: tokens.titleStyle().copyWith(fontSize: 18),
      titleMedium: tokens.titleStyle(),
      bodyLarge: tokens.bodyStyle(color: tokens.text1).copyWith(fontSize: 15),
      bodyMedium: tokens.bodyStyle(),
      labelLarge: tokens.bodyStyle(
        color: tokens.text1,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: tokens.captionStyle(),
      bodySmall: tokens.captionStyle(),
      labelSmall: tokens.captionStyle(color: tokens.text3),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: tokens.sansFontFamily,
      scaffoldBackgroundColor: tokens.bg,
      colorScheme: colorScheme,
      textTheme: baseTextTheme,
      extensions: [tokens],
      dividerColor: tokens.border,
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surface1,
        foregroundColor: tokens.text1,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: baseTextTheme.titleLarge,
        shape: Border(bottom: BorderSide(color: tokens.border, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface1,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(color: tokens.border, width: 1),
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
                  ? BorderSide(color: tokens.accentText, width: 2)
                  : BorderSide.none,
            );
          }),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return primary.withValues(alpha: 0.14);
            }
            if (states.contains(WidgetState.hovered)) {
              return tokens.surface2;
            }
            return null;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          foregroundColor: WidgetStatePropertyAll(tokens.accentText),
          shape: WidgetStateProperty.resolveWith((states) {
            final focused = states.contains(WidgetState.focused);
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusSm),
              side: focused
                  ? BorderSide(color: tokens.accentText, width: 2)
                  : BorderSide.none,
            );
          }),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          elevation: const WidgetStatePropertyAll(0),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: tokens.accentText, width: 2);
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
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          backgroundColor: WidgetStatePropertyAll(primary),
          foregroundColor: WidgetStatePropertyAll(onPrimary),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: tokens.text1, width: 2);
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
        fillColor: tokens.surface2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: tokens.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: tokens.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: tokens.accentText, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: error, width: 2),
        ),
        labelStyle: TextStyle(color: tokens.text2),
        hintStyle: TextStyle(color: tokens.text3),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface1,
        elevation: 0,
        height: 68,
        indicatorColor: tokens.surface3,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? tokens.accentText : tokens.text2,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: tokens.sansFontFamily,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.accentText : tokens.text2,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(color: tokens.borderStrong, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(tokens.radiusLg),
          ),
          side: BorderSide(color: tokens.borderStrong, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        elevation: 0,
        backgroundColor: tokens.surface3,
        contentTextStyle: TextStyle(
          fontFamily: tokens.sansFontFamily,
          color: tokens.text1,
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
