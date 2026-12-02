import 'package:flutter/material.dart';

enum EnclineAccent {
  cobalt('cobalt', 'Cobalt Blue'),
  teal('teal', 'Pine Teal'),
  graphite('graphite', 'Slate Graphite');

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
  final double spaceXs;
  final double spaceSm;
  final double spaceMd;
  final double spaceLg;
  final double spaceXl;
  final double spaceXxl;

  final double radiusSm;
  final double radiusMd;
  final double radiusLg;

  final Color surfaceSubtle;
  final Color surfaceElevated;
  final Color borderSubtle;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  final Color verified;
  final Color verifiedBg;
  final Color verifiedBorder;

  final Color unverified;
  final Color unverifiedBg;
  final Color unverifiedBorder;

  final Color keyMismatch;
  final Color keyMismatchBg;
  final Color keyMismatchBorder;

  final String monoFontFamily;

  const EnclineTokens({
    this.spaceXs = 4,
    this.spaceSm = 8,
    this.spaceMd = 12,
    this.spaceLg = 16,
    this.spaceXl = 24,
    this.spaceXxl = 32,
    this.radiusSm = 8,
    this.radiusMd = 12,
    this.radiusLg = 16,
    required this.surfaceSubtle,
    required this.surfaceElevated,
    required this.borderSubtle,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.verified,
    required this.verifiedBg,
    required this.verifiedBorder,
    required this.unverified,
    required this.unverifiedBg,
    required this.unverifiedBorder,
    required this.keyMismatch,
    required this.keyMismatchBg,
    required this.keyMismatchBorder,
    this.monoFontFamily = 'EnclineMono',
  });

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
      color: color ?? textPrimary,
      letterSpacing: letterSpacing ?? 0.3,
      height: height,
    );
  }

  static const EnclineTokens dark = EnclineTokens(
    surfaceSubtle: Color(0xFF0E141B),
    surfaceElevated: Color(0xFF1A222E),
    borderSubtle: Color(0xFF263142),
    borderStrong: Color(0xFF3A4960),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFAEB9C8),
    textMuted: Color(0xFF94A3B8),
    verified: Color(0xFF34D399),
    verifiedBg: Color(0xFF0C2A21),
    verifiedBorder: Color(0xFF1F6F54),
    unverified: Color(0xFFFBBF24),
    unverifiedBg: Color(0xFF2A210D),
    unverifiedBorder: Color(0xFF785714),
    keyMismatch: Color(0xFFFCA5A5),
    keyMismatchBg: Color(0xFF3B1216),
    keyMismatchBorder: Color(0xFFB91C1C),
  );

  static const EnclineTokens light = EnclineTokens(
    surfaceSubtle: Color(0xFFEDF1F7),
    surfaceElevated: Color(0xFFE4EAF3),
    borderSubtle: Color(0xFFD2DCE8),
    borderStrong: Color(0xFF94A3B8),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF475569),
    verified: Color(0xFF065F46),
    verifiedBg: Color(0xFFECFDF5),
    verifiedBorder: Color(0xFFA7F3D0),
    unverified: Color(0xFF92400E),
    unverifiedBg: Color(0xFFFFFBEB),
    unverifiedBorder: Color(0xFFFDE68A),
    keyMismatch: Color(0xFF991B1B),
    keyMismatchBg: Color(0xFFFEF2F2),
    keyMismatchBorder: Color(0xFFFECACA),
  );

  @override
  EnclineTokens copyWith({
    Color? surfaceSubtle,
    Color? surfaceElevated,
    Color? borderSubtle,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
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
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      verified: verified ?? this.verified,
      verifiedBg: verifiedBg ?? this.verifiedBg,
      verifiedBorder: verifiedBorder ?? this.verifiedBorder,
      unverified: unverified ?? this.unverified,
      unverifiedBg: unverifiedBg ?? this.unverifiedBg,
      unverifiedBorder: unverifiedBorder ?? this.unverifiedBorder,
      keyMismatch: keyMismatch ?? this.keyMismatch,
      keyMismatchBg: keyMismatchBg ?? this.keyMismatchBg,
      keyMismatchBorder: keyMismatchBorder ?? this.keyMismatchBorder,
      monoFontFamily: monoFontFamily,
    );
  }

  @override
  EnclineTokens lerp(ThemeExtension<EnclineTokens>? other, double t) {
    if (other is! EnclineTokens) return this;
    return EnclineTokens(
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      verified: Color.lerp(verified, other.verified, t)!,
      verifiedBg: Color.lerp(verifiedBg, other.verifiedBg, t)!,
      verifiedBorder: Color.lerp(verifiedBorder, other.verifiedBorder, t)!,
      unverified: Color.lerp(unverified, other.unverified, t)!,
      unverifiedBg: Color.lerp(unverifiedBg, other.unverifiedBg, t)!,
      unverifiedBorder: Color.lerp(unverifiedBorder, other.unverifiedBorder, t)!,
      keyMismatch: Color.lerp(keyMismatch, other.keyMismatch, t)!,
      keyMismatchBg: Color.lerp(keyMismatchBg, other.keyMismatchBg, t)!,
      keyMismatchBorder:
          Color.lerp(keyMismatchBorder, other.keyMismatchBorder, t)!,
      monoFontFamily: monoFontFamily,
    );
  }
}

extension BuildContextThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  EnclineTokens get tokens =>
      Theme.of(this).extension<EnclineTokens>() ?? EnclineTokens.dark;

  bool get reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  Duration motionDuration(Duration normal) =>
      reduceMotion ? Duration.zero : normal;
}
