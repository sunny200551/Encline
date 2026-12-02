import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';

class ThemePickerCard extends StatelessWidget {
  const ThemePickerCard({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();
    final tokens = context.tokens;

    return EnclineCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Mode', style: context.textTheme.titleMedium),
          SizedBox(height: tokens.spaceSm),
          Wrap(
            spacing: tokens.spaceSm,
            runSpacing: tokens.spaceSm,
            children: [
              EnclineChoiceChip(
                label: 'Dark',
                icon: Icons.dark_mode_outlined,
                selected: themeController.isDarkMode,
                onSelected: () => themeController.setDarkMode(true),
              ),
              EnclineChoiceChip(
                label: 'Light',
                icon: Icons.light_mode_outlined,
                selected: !themeController.isDarkMode,
                onSelected: () => themeController.setDarkMode(false),
              ),
            ],
          ),
          SizedBox(height: tokens.spaceLg),
          Text('Accent', style: context.textTheme.titleMedium),
          SizedBox(height: tokens.spaceSm),
          Wrap(
            spacing: tokens.spaceSm,
            runSpacing: tokens.spaceSm,
            children: EnclineAccent.values.map((accent) {
              final isSelected = themeController.accent == accent;
              final previewColor =
                  AppTheme.primaryFor(themeController.brightness, accent);

              return Semantics(
                button: true,
                selected: isSelected,
                label: '${accent.label} accent color',
                child: InkWell(
                  onTap: () => themeController.setAccent(accent),
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? previewColor
                          : context.colors.surface,
                      borderRadius: BorderRadius.circular(tokens.radiusMd),
                      border: Border.all(
                        color: isSelected
                            ? previewColor
                            : tokens.borderSubtle,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? context.colors.onPrimary
                                : previewColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            accent.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? context.colors.onPrimary
                                  : tokens.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
