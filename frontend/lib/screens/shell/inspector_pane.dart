import 'package:flutter/material.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';

class InspectorPane extends StatelessWidget {
  final RoomSessionController session;
  final VoidCallback onCompareSafetyNumber;
  final VoidCallback onSetupReconnection;

  const InspectorPane({
    super.key,
    required this.session,
    required this.onCompareSafetyNumber,
    required this.onSetupReconnection,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;
    final room = session.activeRoom;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          left: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(tokens.spaceLg),
        child: room == null
            ? _buildIdleInspector(context)
            : _buildActiveRoomInspector(context),
      ),
    );
  }

  Widget _buildIdleInspector(BuildContext context) {
    final tokens = context.tokens;
    final pubKey = session.myIdentityPublicKeyHex ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Session Inspector', style: context.textTheme.titleMedium),
        SizedBox(height: tokens.spaceMd),
        EnclineCard(
          backgroundColor: tokens.surfaceSubtle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IdenticonWidget(publicKeyHex: pubKey, size: 40),
                  SizedBox(width: tokens.spaceMd),
                  Expanded(
                    child: Text(
                      'Local Device Identity',
                      style: context.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              SizedBox(height: tokens.spaceMd),
              Text(
                pubKey.isEmpty
                    ? 'Generating Ed25519 key...'
                    : SafetyNumber.formatFingerprint(pubKey, maxGroups: 8),
                style: tokens.monoStyle(
                  fontSize: 12,
                  color: tokens.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: tokens.spaceMd),
        EnclineCard(
          backgroundColor: tokens.surfaceSubtle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cipher Suite', style: context.textTheme.titleMedium),
              SizedBox(height: tokens.spaceSm),
              Text(
                'X25519 ECDH · Ed25519 Signatures · ChaCha20-Poly1305 AEAD',
                style: tokens.monoStyle(
                  fontSize: 11.5,
                  color: tokens.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveRoomInspector(BuildContext context) {
    final tokens = context.tokens;
    final room = session.activeRoom!;

    final transportBadge = session.isWebRTCOpen
        ? const EnclineStatusBadge(
            label: 'Direct peer-to-peer',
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
            label: 'Identity Key Mismatch',
            icon: Icons.warning_amber_rounded,
            tone: EnclineBadgeTone.mismatch,
          )
        : (session.isSafetyVerified
            ? const EnclineStatusBadge(
                label: 'Safety Number Verified',
                icon: Icons.verified,
                tone: EnclineBadgeTone.verified,
              )
            : const EnclineStatusBadge(
                label: 'Unverified Peer',
                icon: Icons.gpp_maybe_outlined,
                tone: EnclineBadgeTone.unverified,
              ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Security Inspector', style: context.textTheme.titleMedium),
        SizedBox(height: tokens.spaceMd),
        EnclineCard(
          backgroundColor: tokens.surfaceSubtle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Transport & Verification',
                  style: context.textTheme.labelMedium),
              SizedBox(height: tokens.spaceSm),
              Wrap(
                spacing: tokens.spaceSm,
                runSpacing: tokens.spaceSm,
                children: [
                  transportBadge,
                  verificationBadge,
                ],
              ),
              SizedBox(height: tokens.spaceMd),
              Text(
                'Latency: ${session.latency != null ? '${session.latency} ms' : 'Measuring...'}',
                style: tokens.monoStyle(
                  fontSize: 12,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: tokens.spaceMd),
        EnclineCard(
          backgroundColor: tokens.surfaceSubtle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Session Keys', style: context.textTheme.labelMedium),
              SizedBox(height: tokens.spaceSm),
              Text(
                'Room ID: ${room.id}',
                style: tokens.monoStyle(fontSize: 12.5),
              ),
              SizedBox(height: tokens.spaceXs),
              Text(
                'Local X25519: ${SafetyNumber.shortFingerprint(room.myX25519PublicKeyHex)}',
                style: tokens.monoStyle(
                  fontSize: 11.5,
                  color: tokens.textSecondary,
                ),
              ),
              SizedBox(height: tokens.spaceXs),
              Text(
                'Peer X25519: ${room.peerX25519PublicKeyHex != null ? SafetyNumber.shortFingerprint(room.peerX25519PublicKeyHex!) : 'Waiting...'}',
                style: tokens.monoStyle(
                  fontSize: 11.5,
                  color: tokens.textSecondary,
                ),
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
