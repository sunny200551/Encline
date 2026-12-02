import 'package:flutter/material.dart';
import '../../core/safety_number.dart';
import '../../models/trusted_contact.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_card.dart';

class TrustedContactsSection extends StatelessWidget {
  final List<TrustedContact> contacts;
  final ValueChanged<TrustedContact> onReconnect;
  final ValueChanged<TrustedContact> onRemove;

  const TrustedContactsSection({
    super.key,
    required this.contacts,
    required this.onReconnect,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    if (contacts.isEmpty) {
      return EnclineCard(
        child: Text(
          'No verified contacts pinned yet. Compare safety numbers during a chat session to pin a contact.',
          style: context.textTheme.bodyMedium,
        ),
      );
    }

    return Column(
      children: contacts.map((contact) {
        return Padding(
          padding: EdgeInsets.only(bottom: tokens.spaceSm),
          child: EnclineCard(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spaceMd,
              vertical: tokens.spaceSm,
            ),
            onTap: () => onReconnect(contact),
            semanticLabel: 'Reconnect with trusted contact ${contact.nickname}',
            child: Row(
              children: [
                IdenticonWidget(
                  publicKeyHex: contact.ed25519PublicKeyHex,
                  size: 40,
                ),
                SizedBox(width: tokens.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.nickname,
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        SafetyNumber.shortFingerprint(
                          contact.ed25519PublicKeyHex,
                        ),
                        style: tokens.monoStyle(
                          fontSize: 11.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.link, color: colors.primary),
                  tooltip: 'Reconnect to ${contact.nickname}',
                  onPressed: () => onReconnect(contact),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: colors.error),
                  tooltip: 'Remove ${contact.nickname}',
                  onPressed: () => onRemove(contact),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
