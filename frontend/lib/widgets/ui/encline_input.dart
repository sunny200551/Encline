import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/encline_tokens.dart';

class EnclineTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? label;
  final String? hintText;
  final String? helperText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool enabled;
  final bool obscureText;
  final bool monospace;
  final int? maxLength;
  final int? maxLines;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  const EnclineTextField({
    super.key,
    required this.controller,
    this.label,
    this.hintText,
    this.helperText,
    this.prefixIcon,
    this.suffixIcon,
    this.enabled = true,
    this.obscureText = false,
    this.monospace = false,
    this.maxLength,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.keyboardType,
    this.onSubmitted,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textStyle = monospace
        ? tokens.monoStyle(fontSize: 14, fontWeight: FontWeight.w500)
        : context.textTheme.bodyLarge;

    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      autofocus: autofocus,
      maxLength: maxLength,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      keyboardType: keyboardType,
      onSubmitted: onSubmitted,
      style: textStyle,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        helperText: helperText,
        counterText: '',
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: tokens.textSecondary, size: 20)
            : null,
        suffixIcon: suffixIcon,
      ),
    );
  }
}
