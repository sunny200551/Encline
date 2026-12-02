import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_chip.dart';

class InspectorPane extends StatelessWidget {
  final RoomSessionController session;
  final VoidCallback onCompareSafetyNumber;
  final VoidCallback onSetupReconnection;
  final VoidCallback onCollapse;

  const InspectorPane({
    super.key,
    required this.session,
    required this.onCompareSafetyNumber,
    required this.onSetupReconnection,
    required this.onCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final room = session.activeRoom;

    return Container(
      height: double.infinity,
      decoration: BoxDecoration(
        color: tokens.surface1,
        border: Border(
          left: BorderSide(color: tokens.border, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              tokens.spaceMd,
              tokens.spaceSm,
              tokens.spaceXs,
              tokens.spaceSm,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: tokens.border, width: 1),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    room == null ? 'Session Inspector' : 'Live Session',
                    style: tokens.titleStyle().copyWith(fontSize: 14),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, size: 20),
                  tooltip: 'Collapse inspector',
                  onPressed: onCollapse,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(tokens.spaceMd),
              child: room == null
                  ? _buildIdleInspector(context)
                  : _buildActiveRoomInspector(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdleInspector(BuildContext context) {
    final tokens = context.tokens;
    final pubKey = session.myIdentityPublicKeyHex ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IdenticonWidget(publicKeyHex: pubKey, size: 40),
            SizedBox(width: tokens.spaceSm + 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Device Identity', style: tokens.titleStyle().copyWith(fontSize: 14)),
                  Text('Ed25519 key fingerprint', style: tokens.captionStyle()),
                ],
              ),
            ),
            if (pubKey.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                tooltip: 'Copy fingerprint',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: pubKey));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Identity fingerprint copied.')),
                  );
                },
              ),
          ],
        ),
        SizedBox(height: tokens.spaceMd),
        Container(
          padding: EdgeInsets.all(tokens.spaceMd),
          decoration: BoxDecoration(
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            border: Border.all(color: tokens.border, width: 1),
          ),
          child: SelectableText(
            pubKey.isEmpty
                ? 'Generating device key...'
                : SafetyNumber.formatFingerprint(pubKey, maxGroups: 8),
            style: tokens.monoStyle(
              fontSize: 12,
              color: tokens.text2,
              height: 1.5,
            ),
          ),
        ),
        SizedBox(height: tokens.spaceLg),
        const Divider(),
        SizedBox(height: tokens.spaceMd),
        Text('Readiness', style: tokens.captionStyle()),
        SizedBox(height: tokens.spaceSm),
        Wrap(
          spacing: tokens.spaceSm,
          runSpacing: tokens.spaceSm,
          children: [
            EnclineStatusBadge(
              label: pubKey.isNotEmpty ? 'Identity Ready' : 'Generating Key',
              icon: Icons.verified_user_outlined,
              tone: pubKey.isNotEmpty
                  ? EnclineBadgeTone.verified
                  : EnclineBadgeTone.unverified,
            ),
            EnclineStatusBadge(
              label: kIsWeb ? 'Memory Keystore' : 'Hardware Keystore',
              icon: kIsWeb ? Icons.memory_outlined : Icons.security_outlined,
              tone: EnclineBadgeTone.neutral,
            ),
          ],
        ),
        SizedBox(height: tokens.spaceMd),
        Text(
          'Session telemetry, safety number comparison, and reconnection controls appear here once a room is open.',
          style: tokens.bodyStyle(color: tokens.text2),
        ),
      ],
    );
  }

  Widget _buildActiveRoomInspector(BuildContext context) {
    final tokens = context.tokens;
    final room = session.activeRoom!;

    final transportBadge = session.isWebRTCOpen
        ? const EnclineStatusBadge(
            label: 'Direct',
            icon: Icons.link,
            tone: EnclineBadgeTone.verified,
          )
        : const EnclineStatusBadge(
            label: 'Secure relay',
            icon: Icons.shield_outlined,
            tone: EnclineBadgeTone.neutral,
          );

    final verificationBadge = session.isKeyMismatch
        ? const EnclineStatusBadge(
            label: 'Key mismatch',
            icon: Icons.warning_amber_rounded,
            tone: EnclineBadgeTone.mismatch,
          )
        : (session.isSafetyVerified
            ? const EnclineStatusBadge(
                label: 'Verified',
                icon: Icons.verified,
                tone: EnclineBadgeTone.verified,
              )
            : const EnclineStatusBadge(
                label: 'Unverified',
                icon: Icons.gpp_maybe_outlined,
                tone: EnclineBadgeTone.unverified,
              ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Status', style: tokens.captionStyle()),
        SizedBox(height: tokens.spaceSm),
        Wrap(
          spacing: tokens.spaceSm,
          runSpacing: tokens.spaceSm,
          children: [transportBadge, verificationBadge],
        ),
        SizedBox(height: tokens.spaceMd),
        Text(
          'Latency: ${session.latency != null ? '${session.latency} ms' : 'Measuring...'}',
          style: tokens.monoStyle(fontSize: 12, color: tokens.text2),
        ),
        SizedBox(height: tokens.spaceLg),
        const Divider(),
        SizedBox(height: tokens.spaceMd),
        Text('Session Keys', style: tokens.captionStyle()),
        SizedBox(height: tokens.spaceSm),
        Container(
          padding: EdgeInsets.all(tokens.spaceMd),
          decoration: BoxDecoration(
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            border: Border.all(color: tokens.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Room ${room.id}', style: tokens.monoStyle(fontSize: 13)),
              SizedBox(height: tokens.spaceXs),
              Text(
                'Local: ${SafetyNumber.shortFingerprint(room.myX25519PublicKeyHex)}',
                style: tokens.monoStyle(fontSize: 11.5, color: tokens.text2),
              ),
              SizedBox(height: tokens.spaceXs),
              Text(
                'Peer: ${room.peerX25519PublicKeyHex != null ? SafetyNumber.shortFingerprint(room.peerX25519PublicKeyHex!) : 'Waiting...'}',
                style: tokens.monoStyle(fontSize: 11.5, color: tokens.text2),
              ),
            ],
          ),
        ),
        SizedBox(height: tokens.spaceLg),
        if (room.peerEd25519PublicKeyHex != null) ...[
          EnclinePrimaryButton(
            label: 'Safety Number & QR',
            icon: Icons.qr_code_2_outlined,
            onPressed: onCompareSafetyNumber,
          ),
          SizedBox(height: tokens.spaceSm),
        ],
        EnclineSecondaryButton(
          label: 'Setup Reconnection',
          icon: Icons.key_outlined,
          onPressed: onSetupReconnection,
        ),
      ],
    );
  }
}
