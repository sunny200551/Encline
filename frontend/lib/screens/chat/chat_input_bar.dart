import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';

class ChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isConnected;
  final VoidCallback onSend;

  const ChatInputBar({
    super.key,
    required this.controller,
    required this.isConnected,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spaceMd,
        vertical: tokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, maxHeight: 140),
              child: TextField(
                controller: controller,
                enabled: isConnected,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.send,
                onSubmitted: isConnected ? (_) => onSend() : null,
                style: context.textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: isConnected
                      ? 'Write an encrypted message...'
                      : 'Waiting for secure key handshake...',
                  filled: true,
                  fillColor: tokens.surfaceSubtle,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: tokens.spaceSm),
          Semantics(
            button: true,
            enabled: isConnected,
            label: 'Send encrypted message',
            child: IconButton.filled(
              onPressed: isConnected ? onSend : null,
              icon: const Icon(Icons.send_rounded, size: 20),
              tooltip: 'Send',
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return tokens.surfaceElevated;
                  }
                  return colors.primary;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return tokens.textMuted;
                  }
                  return colors.onPrimary;
                }),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(tokens.radiusMd),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
