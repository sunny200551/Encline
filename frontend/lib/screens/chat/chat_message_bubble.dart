import 'package:flutter/material.dart';
import '../../models/message.dart';
import '../../theme/encline_tokens.dart';

class ChatMessageBubble extends StatelessWidget {
  final Message message;
  final bool isSessionVerified;
  final bool isKeyMismatch;
  final int messageExpirationMinutes;
  final bool isCompactContainer;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isSessionVerified,
    required this.isKeyMismatch,
    required this.messageExpirationMinutes,
    this.isCompactContainer = false,
  });

  String? _remainingMessageLabel() {
    if (messageExpirationMinutes <= 0) return null;
    final elapsedSec = DateTime.now().difference(message.timestamp).inSeconds;
    final totalSec = messageExpirationMinutes * 60;
    final remaining = totalSec - elapsedSec;
    if (remaining <= 0) return 'expiring';
    if (remaining < 60) return '${remaining}s';
    final mins = (remaining / 60).ceil();
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    if (message.isSystem) {
      return Center(
        child: Container(
          margin: EdgeInsets.symmetric(vertical: tokens.spaceSm),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surfaceElevated,
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Text(
            message.text,
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
            ),
          ),
        ),
      );
    }

    final isMe = message.isMe;
    final bgColor = isMe ? colors.primary : colors.surface;
    final fgColor = isMe ? colors.onPrimary : tokens.textPrimary;
    final metaColor = isMe
        ? colors.onPrimary.withValues(alpha: 0.85)
        : tokens.textMuted;

    final verifiedColor = isMe
        ? colors.onPrimary.withValues(alpha: 0.9)
        : (isKeyMismatch ? tokens.keyMismatch : tokens.verified);

    final timeStr =
        '${message.timestamp.hour.toString().padLeft(2, '0')}:${message.timestamp.minute.toString().padLeft(2, '0')}';
    final ttlLabel = _remainingMessageLabel();

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Semantics(
        label:
            '${isMe ? 'Sent' : 'Received'} message at $timeStr, ${isSessionVerified && !isKeyMismatch ? 'signature verified' : 'unverified'}: ${message.text}',
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width *
                (isCompactContainer ? 0.56 : 0.78),
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(tokens.radiusMd),
              topRight: Radius.circular(tokens.radiusMd),
              bottomLeft: Radius.circular(isMe ? tokens.radiusMd : 2),
              bottomRight: Radius.circular(isMe ? 2 : tokens.radiusMd),
            ),
            border: isMe
                ? null
                : Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.text,
                style: context.textTheme.bodyLarge?.copyWith(color: fgColor),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    timeStr,
                    style: tokens.monoStyle(fontSize: 10.5, color: metaColor),
                  ),
                  if (ttlLabel != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer_outlined, size: 11, color: metaColor),
                        const SizedBox(width: 2),
                        Text(
                          ttlLabel,
                          style:
                              tokens.monoStyle(fontSize: 10.5, color: metaColor),
                        ),
                      ],
                    ),
                  Semantics(
                    label: isSessionVerified && !isKeyMismatch
                        ? 'Ed25519 signature verified'
                        : 'Signature unverified',
                    child: Icon(
                      isSessionVerified && !isKeyMismatch
                          ? Icons.verified
                          : Icons.gpp_maybe_outlined,
                      size: 13,
                      color: verifiedColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
