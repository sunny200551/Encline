import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/safety_number.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';

class IdentityFingerprintCard extends StatelessWidget {
  final String publicKeyHex;

  const IdentityFingerprintCard({
    super.key,
    required this.publicKeyHex,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final storageBadge = kIsWeb
        ? 'Session Memory Only (Web)'
        : 'Hardware-Backed Keystore';

    return EnclineCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdenticonWidget(publicKeyHex: publicKeyHex, size: 48),
              SizedBox(width: tokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Own Ed25519 Identity',
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    EnclineStatusBadge(
                      label: storageBadge,
                      icon: kIsWeb
                          ? Icons.memory_outlined
                          : Icons.verified_user_outlined,
                      tone: EnclineBadgeTone.verified,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spaceMd),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(tokens.spaceMd),
            decoration: BoxDecoration(
              color: tokens.surfaceSubtle,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              border: Border.all(color: tokens.borderSubtle, width: 1),
            ),
            child: SelectableText(
              publicKeyHex.isEmpty
                  ? 'Initializing identity keypair...'
                  : SafetyNumber.formatFingerprint(publicKeyHex),
              style: tokens.monoStyle(
                fontSize: 12.5,
                color: tokens.textSecondary,
                height: 1.5,
              ),
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          EnclineSecondaryButton(
            label: 'Copy Fingerprint',
            icon: Icons.copy,
            onPressed: publicKeyHex.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: publicKeyHex));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Identity fingerprint copied.'),
                      ),
                    );
                  },
          ),
        ],
      ),
    );
  }
}
