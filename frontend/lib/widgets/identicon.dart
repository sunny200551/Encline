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
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(size * 0.28),
            border: Border.all(color: tokens.border, width: 1),
          ),
          child: Icon(
            Icons.person_outline,
            size: size * 0.52,
            color: tokens.text3,
          ),
        ),
      );
    }

    return Semantics(
      label: 'Monochrome cryptographic fingerprint pattern',
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.14),
        decoration: BoxDecoration(
          color: tokens.surface2,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: tokens.borderStrong, width: 1),
        ),
        child: CustomPaint(
          size: Size(size, size),
          painter: _IdenticonPainter(
            hex: publicKeyHex,
            baseBlockColor: tokens.text1,
            accentBlockColor: tokens.accentText,
          ),
        ),
      ),
    );
  }
}

class _IdenticonPainter extends CustomPainter {
  final String hex;
  final Color baseBlockColor;
  final Color accentBlockColor;

  _IdenticonPainter({
    required this.hex,
    required this.baseBlockColor,
    required this.accentBlockColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / 5;
    final basePaint = Paint()
      ..color = baseBlockColor
      ..style = PaintingStyle.fill;
    final accentPaint = Paint()
      ..color = accentBlockColor
      ..style = PaintingStyle.fill;

    final startOffset = hex.length > 17 ? 2 : 0;
    final activeCells = <(int, int)>[];

    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 3; c++) {
        final charIndex = startOffset + (r * 3 + c);
        if (charIndex >= hex.length) continue;
        final val = int.tryParse(hex[charIndex], radix: 16) ?? 0;
        if (val % 2 == 0) {
          activeCells.add((r, c));
        }
      }
    }

    // Ensure at least one accent block if hash parity yields none
    final accentSlot = activeCells.isEmpty
        ? null
        : activeCells[
            (int.tryParse(hex[0], radix: 16) ?? 0) % activeCells.length];

    for (final cell in activeCells) {
      final (r, c) = cell;
      final isAccentCenter = accentSlot == cell;
      final paintLeft = isAccentCenter ? accentPaint : basePaint;

      final rectL = Rect.fromLTWH(
        c * cellSize,
        r * cellSize,
        cellSize * 0.86,
        cellSize * 0.86,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rectL, Radius.circular(cellSize * 0.2)),
        paintLeft,
      );

      if (c < 2) {
        final rectR = Rect.fromLTWH(
          (4 - c) * cellSize,
          r * cellSize,
          cellSize * 0.86,
          cellSize * 0.86,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rectR, Radius.circular(cellSize * 0.2)),
          basePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IdenticonPainter oldDelegate) =>
      oldDelegate.hex != hex ||
      oldDelegate.baseBlockColor != baseBlockColor ||
      oldDelegate.accentBlockColor != accentBlockColor;
}
