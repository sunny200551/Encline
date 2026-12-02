import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';

class RoomShareCard extends StatelessWidget {
  final String roomId;
  final VoidCallback onEnterChat;

  const RoomShareCard({
    super.key,
    required this.roomId,
    required this.onEnterChat,
  });

  static String buildInviteLink(
    String roomId, {
    bool isWebOverride = kIsWeb,
    String? webOrigin,
  }) {
    final normalized = roomId.trim().toUpperCase();
    if (isWebOverride) {
      final origin = webOrigin ?? Uri.base.origin;
      return '$origin/#/join?room=$normalized';
    }
    return 'encline://join?room=$normalized';
  }

  String get _inviteLink => buildInviteLink(roomId);

  void _copy(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnclineCard(
          child: Column(
            children: [
              const EnclineStatusBadge(
                label: 'Room Ready · X25519 + Ed25519 Armed',
                icon: Icons.verified_user_outlined,
                tone: EnclineBadgeTone.verified,
              ),
              SizedBox(height: tokens.spaceLg),
              Text(
                'Room ID',
                style: context.textTheme.labelMedium,
              ),
              SizedBox(height: tokens.spaceXs),
              SelectableText(
                roomId,
                style: tokens.monoStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                ),
              ),
              SizedBox(height: tokens.spaceLg),
              Semantics(
                label: 'QR code containing only room ID $roomId',
                child: Container(
                  padding: EdgeInsets.all(tokens.spaceMd),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(tokens.radiusMd),
                    border: Border.all(color: tokens.borderSubtle, width: 1),
                  ),
                  child: QrImageView(
                    data: _inviteLink,
                    version: QrVersions.auto,
                    size: 188,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
              SizedBox(height: tokens.spaceMd),
              Text(
                'Invite link carries only the room ID. After joining, compare safety numbers in chat to rule out interception.',
                textAlign: TextAlign.center,
                style: context.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        SizedBox(height: tokens.spaceLg),
        Wrap(
          spacing: tokens.spaceMd,
          runSpacing: tokens.spaceSm,
          children: [
            EnclineSecondaryButton(
              label: 'Copy Link',
              icon: Icons.link,
              onPressed: () =>
                  _copy(context, _inviteLink, 'Invite link copied.'),
            ),
            EnclineSecondaryButton(
              label: 'Copy Code',
              icon: Icons.copy,
              onPressed: () => _copy(context, roomId, 'Room ID copied.'),
            ),
          ],
        ),
        SizedBox(height: tokens.spaceMd),
        EnclinePrimaryButton(
          label: 'Open Chat Room',
          icon: Icons.chat_bubble_outline,
          onPressed: onEnterChat,
        ),
      ],
    );
  }
}
