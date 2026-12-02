import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';

class EnclineCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const EnclineCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;
    final radius = BorderRadius.circular(tokens.radiusLg);
    final bg = backgroundColor ?? colors.surface;
    final border = borderColor ?? tokens.borderSubtle;

    final cardContent = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: border, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: radius,
                focusColor: colors.primary.withValues(alpha: 0.12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: padding ?? EdgeInsets.all(tokens.spaceLg),
                    child: child,
                  ),
                ),
              )
            : Padding(
                padding: padding ?? EdgeInsets.all(tokens.spaceLg),
                child: child,
              ),
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        button: onTap != null,
        label: semanticLabel,
        child: cardContent,
      );
    }
    return cardContent;
  }
}
