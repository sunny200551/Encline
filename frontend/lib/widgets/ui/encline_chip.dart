import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';

class EnclineChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  const EnclineChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onSelected,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        focusColor: colors.primary.withValues(alpha: 0.16),
        child: AnimatedContainer(
          duration: context.motionDuration(const Duration(milliseconds: 160)),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.surface,
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            border: Border.all(
              color: selected ? colors.primary : tokens.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.onPrimary : tokens.textSecondary,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? colors.onPrimary : tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum EnclineBadgeTone { verified, unverified, mismatch, neutral }

class EnclineStatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final EnclineBadgeTone tone;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const EnclineStatusBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.tone,
    this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final Color fg;
    final Color bg;
    final Color border;

    switch (tone) {
      case EnclineBadgeTone.verified:
        fg = tokens.verified;
        bg = tokens.verifiedBg;
        border = tokens.verifiedBorder;
      case EnclineBadgeTone.unverified:
        fg = tokens.unverified;
        bg = tokens.unverifiedBg;
        border = tokens.unverifiedBorder;
      case EnclineBadgeTone.mismatch:
        fg = tokens.keyMismatch;
        bg = tokens.keyMismatchBg;
        border = tokens.keyMismatchBorder;
      case EnclineBadgeTone.neutral:
        fg = tokens.textSecondary;
        bg = tokens.surfaceElevated;
        border = tokens.borderSubtle;
    }

    final pill = Container(
      constraints: BoxConstraints(minHeight: onTap != null ? 48 : 28),
      padding: EdgeInsets.symmetric(
        horizontal: 10,
        vertical: onTap != null ? 8 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(label: semanticLabel ?? label, child: pill);
    }

    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
        child: pill,
      ),
    );
  }
}
