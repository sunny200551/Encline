import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
        color: tokens.surface1,
        border: Border(
          top: BorderSide(color: tokens.border, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Focus(
              onKeyEvent: (node, event) {
                if (!isConnected) return KeyEventResult.ignored;
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.enter &&
                    !HardwareKeyboard.instance.isShiftPressed) {
                  onSend();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, maxHeight: 140),
                child: TextField(
                  controller: controller,
                  enabled: isConnected,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.send,
                  onSubmitted: isConnected ? (_) => onSend() : null,
                  style: tokens.bodyStyle(color: tokens.text1).copyWith(
                    fontSize: 15,
                  ),
                  decoration: InputDecoration(
                    hintText: isConnected
                        ? 'Write an encrypted message...'
                        : 'Waiting for secure key handshake...',
                    filled: true,
                    fillColor: tokens.surface2,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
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
              icon: const Icon(Icons.arrow_upward_rounded, size: 22),
              tooltip: 'Send (Enter)',
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
                fixedSize: const WidgetStatePropertyAll(Size(48, 48)),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return tokens.surface3;
                  }
                  return colors.primary;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return tokens.text3;
                  }
                  return colors.onPrimary;
                }),
                shape: const WidgetStatePropertyAll(CircleBorder()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
