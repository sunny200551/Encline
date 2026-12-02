import 'package:flutter/material.dart';

enum EnclineAccent {
  cobalt('cobalt', 'Cobalt'),
  teal('teal', 'Pine Teal'),
  graphite('graphite', 'Graphite');

  final String key;
  final String label;

  const EnclineAccent(this.key, this.label);

  static EnclineAccent fromKey(String key) {
    return EnclineAccent.values.firstWhere(
      (a) => a.key == key,
      orElse: () => EnclineAccent.cobalt,
    );
  }
}

@immutable
class EnclineTokens extends ThemeExtension<EnclineTokens> {
  // 8pt grid spacing scale
  final double spaceXs;
  final double spaceSm;
  final double spaceMd;
  final double spaceLg;
  final double spaceXl;
  final double spaceXxl;

  // Radii: 12 / 16 / 20
  final double radiusSm;
  final double radiusMd;
  final double radiusLg;

  // Surfaces & borders
  final Color bg;
  final Color surface1;
  final Color surface2;
  final Color surface3;
  final Color border;
  final Color borderStrong;

  // Text hierarchy
  final Color text1;
  final Color text2;
  final Color text3;

  // Semantic accent foreground link color (WCAG AA on bg/surface1)
  final Color accentText;

  // Status tokens (12% alpha chip bg)
  final Color verified;
  final Color verifiedBg;
  final Color verifiedBorder;

  final Color unverified;
  final Color unverifiedBg;
  final Color unverifiedBorder;

  final Color keyMismatch;
  final Color keyMismatchBg;
  final Color keyMismatchBorder;

  final String sansFontFamily;
  final String monoFontFamily;

  const EnclineTokens({
    this.spaceXs = 4,
    this.spaceSm = 8,
    this.spaceMd = 16,
    this.spaceLg = 24,
    this.spaceXl = 32,
    this.spaceXxl = 40,
    this.radiusSm = 12,
    this.radiusMd = 16,
    this.radiusLg = 20,
    required this.bg,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.border,
    required this.borderStrong,
    required this.text1,
    required this.text2,
    required this.text3,
    required this.accentText,
    required this.verified,
    required this.verifiedBg,
    required this.verifiedBorder,
    required this.unverified,
    required this.unverifiedBg,
    required this.unverifiedBorder,
    required this.keyMismatch,
    required this.keyMismatchBg,
    required this.keyMismatchBorder,
    this.sansFontFamily = 'Geist',
    this.monoFontFamily = 'GeistMono',
  });

  // Compatibility aliases matching existing component expectations
  Color get surfaceSubtle => surface2;
  Color get surfaceElevated => surface3;
  Color get borderSubtle => border;
  Color get textPrimary => text1;
  Color get textSecondary => text2;
  Color get textMuted => text3;

  // Explicit Type Scale: display, title, body, caption, mono
  TextStyle displayStyle({Color? color}) => TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 26,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        height: 1.2,
        color: color ?? text1,
      );

  TextStyle titleStyle({Color? color, FontWeight fontWeight = FontWeight.w600}) =>
      TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 16,
        fontWeight: fontWeight,
        letterSpacing: -0.2,
        height: 1.35,
        color: color ?? text1,
      );

  TextStyle bodyStyle({Color? color, FontWeight fontWeight = FontWeight.w400}) =>
      TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 14,
        fontWeight: fontWeight,
        height: 1.45,
        color: color ?? text2,
      );

  TextStyle captionStyle({Color? color, FontWeight fontWeight = FontWeight.w500}) =>
      TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 12,
        fontWeight: fontWeight,
        height: 1.35,
        color: color ?? text2,
      );

  TextStyle monoStyle({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? text1,
      letterSpacing: letterSpacing ?? 0.25,
      height: height ?? 1.4,
    );
  }

  TextStyle wordmarkStyle({double fontSize = 18, Color? color}) => TextStyle(
        fontFamily: sansFontFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: 3.4,
        color: color ?? text1,
      );

  static EnclineTokens darkFor(Color accentTextColor) {
    const v = Color(0xFF34D399);
    const u = Color(0xFFFBBF24);
    const m = Color(0xFFF87171);
    return EnclineTokens(
      bg: const Color(0xFF000000),
      surface1: const Color(0xFF0A0A0A),
      surface2: const Color(0xFF121212),
      surface3: const Color(0xFF1A1A1A),
      border: const Color(0xFF1F1F1F),
      borderStrong: const Color(0xFF2E2E2E),
      text1: const Color(0xFFFAFAFA),
      text2: const Color(0xFFA3A3A3),
      text3: const Color(0xFF7A7A7A),
      accentText: accentTextColor,
      verified: v,
      verifiedBg: v.withValues(alpha: 0.12),
      verifiedBorder: v.withValues(alpha: 0.30),
      unverified: u,
      unverifiedBg: u.withValues(alpha: 0.12),
      unverifiedBorder: u.withValues(alpha: 0.30),
      keyMismatch: m,
      keyMismatchBg: m.withValues(alpha: 0.12),
      keyMismatchBorder: m.withValues(alpha: 0.30),
    );
  }

  static EnclineTokens lightFor(Color accentTextColor) {
    const v = Color(0xFF047857);
    const u = Color(0xFF92400E);
    const m = Color(0xFFB91C1C);
    return EnclineTokens(
      bg: const Color(0xFFFFFFFF),
      surface1: const Color(0xFFFAFAFA),
      surface2: const Color(0xFFF4F4F5),
      surface3: const Color(0xFFE4E4E7),
      border: const Color(0xFFE4E4E7),
      borderStrong: const Color(0xFFD4D4D8),
      text1: const Color(0xFF09090B),
      text2: const Color(0xFF52525B),
      text3: const Color(0xFF71717A),
      accentText: accentTextColor,
      verified: v,
      verifiedBg: v.withValues(alpha: 0.12),
      verifiedBorder: v.withValues(alpha: 0.28),
      unverified: u,
      unverifiedBg: u.withValues(alpha: 0.12),
      unverifiedBorder: u.withValues(alpha: 0.28),
      keyMismatch: m,
      keyMismatchBg: m.withValues(alpha: 0.12),
      keyMismatchBorder: m.withValues(alpha: 0.28),
    );
  }

  @override
  EnclineTokens copyWith({
    Color? bg,
    Color? surface1,
    Color? surface2,
    Color? surface3,
    Color? border,
    Color? borderStrong,
    Color? text1,
    Color? text2,
    Color? text3,
    Color? accentText,
    Color? verified,
    Color? verifiedBg,
    Color? verifiedBorder,
    Color? unverified,
    Color? unverifiedBg,
    Color? unverifiedBorder,
    Color? keyMismatch,
    Color? keyMismatchBg,
    Color? keyMismatchBorder,
  }) {
    return EnclineTokens(
      spaceXs: spaceXs,
      spaceSm: spaceSm,
      spaceMd: spaceMd,
      spaceLg: spaceLg,
      spaceXl: spaceXl,
      spaceXxl: spaceXxl,
      radiusSm: radiusSm,
      radiusMd: radiusMd,
      radiusLg: radiusLg,
      bg: bg ?? this.bg,
      surface1: surface1 ?? this.surface1,
      surface2: surface2 ?? this.surface2,
      surface3: surface3 ?? this.surface3,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      text1: text1 ?? this.text1,
      text2: text2 ?? this.text2,
      text3: text3 ?? this.text3,
      accentText: accentText ?? this.accentText,
      verified: verified ?? this.verified,
      verifiedBg: verifiedBg ?? this.verifiedBg,
      verifiedBorder: verifiedBorder ?? this.verifiedBorder,
      unverified: unverified ?? this.unverified,
      unverifiedBg: unverifiedBg ?? this.unverifiedBg,
      unverifiedBorder: unverifiedBorder ?? this.unverifiedBorder,
      keyMismatch: keyMismatch ?? this.keyMismatch,
      keyMismatchBg: keyMismatchBg ?? this.keyMismatchBg,
      keyMismatchBorder: keyMismatchBorder ?? this.keyMismatchBorder,
      sansFontFamily: sansFontFamily,
      monoFontFamily: monoFontFamily,
    );
  }

  @override
  EnclineTokens lerp(ThemeExtension<EnclineTokens>? other, double t) {
    if (other is! EnclineTokens) return this;
    return EnclineTokens(
      spaceXs: spaceXs,
      spaceSm: spaceSm,
      spaceMd: spaceMd,
      spaceLg: spaceLg,
      spaceXl: spaceXl,
      spaceXxl: spaceXxl,
      radiusSm: radiusSm,
      radiusMd: radiusMd,
      radiusLg: radiusLg,
      bg: Color.lerp(bg, other.bg, t)!,
      surface1: Color.lerp(surface1, other.surface1, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      surface3: Color.lerp(surface3, other.surface3, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      text1: Color.lerp(text1, other.text1, t)!,
      text2: Color.lerp(text2, other.text2, t)!,
      text3: Color.lerp(text3, other.text3, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      verified: Color.lerp(verified, other.verified, t)!,
      verifiedBg: Color.lerp(verifiedBg, other.verifiedBg, t)!,
      verifiedBorder: Color.lerp(verifiedBorder, other.verifiedBorder, t)!,
      unverified: Color.lerp(unverified, other.unverified, t)!,
      unverifiedBg: Color.lerp(unverifiedBg, other.unverifiedBg, t)!,
      unverifiedBorder:
          Color.lerp(unverifiedBorder, other.unverifiedBorder, t)!,
      keyMismatch: Color.lerp(keyMismatch, other.keyMismatch, t)!,
      keyMismatchBg: Color.lerp(keyMismatchBg, other.keyMismatchBg, t)!,
      keyMismatchBorder:
          Color.lerp(keyMismatchBorder, other.keyMismatchBorder, t)!,
      sansFontFamily: sansFontFamily,
      monoFontFamily: monoFontFamily,
    );
  }
}

extension BuildContextThemeX on BuildContext {
  EnclineTokens get tokens =>
      Theme.of(this).extension<EnclineTokens>() ??
      EnclineTokens.darkFor(const Color(0xFF6C9BFF));
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;

  bool get reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  Duration motionDuration(Duration normal) =>
      reduceMotion ? Duration.zero : normal;
}
