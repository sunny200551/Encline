import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';

/// Flat opacity pulse placeholder (never shimmer/gradient).
class EnclinePulseBox extends StatefulWidget {
  final double height;
  final double? width;
  final double? borderRadius;

  const EnclinePulseBox({
    super.key,
    required this.height,
    this.width,
    this.borderRadius,
  });

  @override
  State<EnclinePulseBox> createState() => _EnclinePulseBoxState();
}

class _EnclinePulseBoxState extends State<EnclinePulseBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.35,
      upperBound: 0.9,
      value: 0.65,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller.stop();
      _controller.value = 0.65;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return FadeTransition(
      opacity: _controller,
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: tokens.surface2,
          borderRadius: BorderRadius.circular(widget.borderRadius ?? tokens.radiusSm),
          border: Border.all(color: tokens.border, width: 1),
        ),
      ),
    );
  }
}
