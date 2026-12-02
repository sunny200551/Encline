import 'package:flutter/material.dart';
import '../theme/encline_tokens.dart';

class IdenticonWidget extends StatelessWidget {
  final String publicKeyHex;
  final double size;

  const IdenticonWidget({
    super.key,
    required this.publicKeyHex,
    this.size = 40.0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    if (publicKeyHex.isEmpty) {
      return Semantics(
        label: 'Pending peer identity mark',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: tokens.surfaceElevated,
            borderRadius: BorderRadius.circular(size * 0.28),
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Icon(
            Icons.person_outline,
            size: size * 0.55,
            color: tokens.textMuted,
          ),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mainColor = _getColorFromHex(publicKeyHex, isDark: isDark);

    return Semantics(
      label: 'Cryptographic key fingerprint pattern',
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.12),
        decoration: BoxDecoration(
          color: tokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: tokens.borderStrong, width: 1),
        ),
        child: CustomPaint(
          size: Size(size, size),
          painter: _IdenticonPainter(publicKeyHex, mainColor),
        ),
      ),
    );
  }

  Color _getColorFromHex(String hex, {required bool isDark}) {
    var sum = 0;
    for (var i = 0; i < hex.length; i++) {
      sum += hex.codeUnitAt(i);
    }
    final hue = ((sum * 17) % 360).toDouble();
    return HSLColor.fromAHSL(
      1.0,
      hue,
      0.55,
      isDark ? 0.62 : 0.42,
    ).toColor();
  }
}

class _IdenticonPainter extends CustomPainter {
  final String hex;
  final Color fillColor;

  _IdenticonPainter(this.hex, this.fillColor);

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / 5;
    final paint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final startOffset = hex.length > 17 ? 2 : 0;

    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 3; c++) {
        final charIndex = startOffset + (r * 3 + c);
        if (charIndex >= hex.length) continue;

        final val = int.tryParse(hex[charIndex], radix: 16) ?? 0;
        if (val % 2 == 0) {
          final rectL = Rect.fromLTWH(
            c * cellSize,
            r * cellSize,
            cellSize * 0.9,
            cellSize * 0.9,
          );
          final rectR = Rect.fromLTWH(
            (4 - c) * cellSize,
            r * cellSize,
            cellSize * 0.9,
            cellSize * 0.9,
          );

          final rrectL = RRect.fromRectAndRadius(
            rectL,
            Radius.circular(cellSize * 0.22),
          );
          final rrectR = RRect.fromRectAndRadius(
            rectR,
            Radius.circular(cellSize * 0.22),
          );

          canvas.drawRRect(rrectL, paint);
          if (c < 2) {
            canvas.drawRRect(rrectR, paint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IdenticonPainter oldDelegate) {
    return oldDelegate.hex != hex || oldDelegate.fillColor != fillColor;
  }
}
