import 'package:flutter/material.dart';
import '../../core/room_session_controller.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_chip.dart';

class ChatHeader extends StatelessWidget {
  final String displayName;
  final RoomSessionController controller;
  final String roomTimeRemaining;
  final int messageExpirationMinutes;
  final bool showBackButton;
  final bool showTelemetry;
  final VoidCallback? onBack;
  final VoidCallback onToggleTelemetry;
  final VoidCallback onOpenSafetyNumber;
  final VoidCallback onSetupReconnection;
  final VoidCallback onDestroyRoom;

  const ChatHeader({
    super.key,
    required this.displayName,
    required this.controller,
    required this.roomTimeRemaining,
    required this.messageExpirationMinutes,
    required this.showBackButton,
    required this.showTelemetry,
    this.onBack,
    required this.onToggleTelemetry,
    required this.onOpenSafetyNumber,
    required this.onSetupReconnection,
    required this.onDestroyRoom,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;
    final peerPub = controller.activeRoom?.peerEd25519PublicKeyHex ?? '';

    final transportLabel =
        controller.isWebRTCOpen ? 'Direct peer-to-peer' : 'Secure relay';
    final transportTone = controller.isWebRTCOpen
        ? EnclineBadgeTone.verified
        : EnclineBadgeTone.neutral;
    final transportIcon =
        controller.isWebRTCOpen ? Icons.link : Icons.shield_outlined;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spaceMd,
        vertical: tokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showBackButton) ...[
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Back',
                  onPressed: onBack,
                ),
                const SizedBox(width: 4),
              ],
              IdenticonWidget(publicKeyHex: peerPub, size: 40),
              SizedBox(width: tokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.titleMedium,
                          ),
                        ),
                        if (controller.isPeerVerified &&
                            !controller.isKeyMismatch) ...[
                          const SizedBox(width: 6),
                          Semantics(
                            label: controller.isSafetyVerified
                                ? 'Safety number verified'
                                : 'Handshake signature verified',
                            child: Icon(
                              controller.isSafetyVerified
                                  ? Icons.verified
                                  : Icons.verified_outlined,
                              size: 16,
                              color: tokens.verified,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      button: true,
                      label:
                          'Connection mode: $transportLabel. Tap to inspect telemetry.',
                      child: InkWell(
                        onTap: onToggleTelemetry,
                        borderRadius: BorderRadius.circular(tokens.radiusSm),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                transportIcon,
                                size: 13,
                                color: controller.isWebRTCOpen
                                    ? tokens.verified
                                    : tokens.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  transportLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: controller.isWebRTCOpen
                                        ? tokens.verified
                                        : tokens.textSecondary,
                                  ),
                                ),
                              ),
                              Icon(
                                showTelemetry
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                size: 14,
                                color: tokens.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.qr_code_2_outlined),
                tooltip: 'Compare Safety Number',
                onPressed: onOpenSafetyNumber,
              ),
              IconButton(
                icon: const Icon(Icons.key_outlined),
                tooltip: 'Setup Reconnection',
                onPressed: onSetupReconnection,
              ),
              IconButton(
                icon: Icon(Icons.delete_forever_outlined, color: colors.error),
                tooltip: 'Destroy Conversation',
                onPressed: onDestroyRoom,
              ),
            ],
          ),
          SizedBox(height: tokens.spaceXs),
          Wrap(
            spacing: tokens.spaceSm,
            runSpacing: tokens.spaceXs,
            children: [
              EnclineStatusBadge(
                label: transportLabel,
                icon: transportIcon,
                tone: transportTone,
              ),
              EnclineStatusBadge(
                label: 'Room: $roomTimeRemaining',
                icon: Icons.hourglass_bottom,
                tone: EnclineBadgeTone.neutral,
                semanticLabel: 'Room expires in $roomTimeRemaining',
              ),
              EnclineStatusBadge(
                label: messageExpirationMinutes > 0
                    ? 'Disappearing: ${messageExpirationMinutes}m'
                    : 'Disappearing: Off',
                icon: Icons.timer_outlined,
                tone: messageExpirationMinutes > 0
                    ? EnclineBadgeTone.unverified
                    : EnclineBadgeTone.neutral,
                semanticLabel: messageExpirationMinutes > 0
                    ? 'Messages disappear after $messageExpirationMinutes minutes'
                    : 'Disappearing messages off',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
