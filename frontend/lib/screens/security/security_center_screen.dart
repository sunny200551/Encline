import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../models/trusted_contact.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import 'identity_fingerprint_card.dart';
import 'theme_picker_card.dart';
import 'trusted_contacts_section.dart';

class SecurityCenterScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onBack;
  final ValueChanged<TrustedContact>? onReconnectContact;

  const SecurityCenterScreen({
    super.key,
    this.isEmbedded = false,
    this.onBack,
    this.onReconnectContact,
  });

  @override
  State<SecurityCenterScreen> createState() => _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends State<SecurityCenterScreen> {
  List<TrustedContact> _contacts = [];
  bool _loadingContacts = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final controller = context.read<RoomSessionController>();
    await controller.getOrCreateIdentityPublicKeyHex();
    final contacts = await controller.storage.getTrustedContacts();
    if (mounted) {
      setState(() {
        _contacts = contacts;
        _loadingContacts = false;
      });
    }
  }

  Future<void> _removeContact(TrustedContact contact) async {
    await context
        .read<RoomSessionController>()
        .removeContact(contact.ed25519PublicKeyHex);
    await _loadData();
  }

  Future<void> _wipeAllData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wipe All Local Data?'),
        content: const Text(
          'This will permanently shred local message logs, recent rooms, trusted contacts, and device identity keys. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ctx.colors.error,
              foregroundColor: ctx.colors.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Shred Everything'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final controller = context.read<RoomSessionController>();
    await controller.destroyActiveRoom();
    await controller.storage.wipeAllData();
    await controller.getOrCreateIdentityPublicKeyHex();
    await _loadData();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All local data and identity keys shredded.'),
      ),
    );
    if (widget.onBack != null) {
      widget.onBack!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RoomSessionController>();
    final tokens = context.tokens;
    final colors = context.colors;

    final content = SingleChildScrollView(
      padding: EdgeInsets.all(tokens.spaceXl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isEmbedded) ...[
                Row(
                  children: [
                    if (widget.onBack != null)
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Back',
                        onPressed: widget.onBack,
                      ),
                    Expanded(
                      child: Text(
                        'Security Center',
                        style: context.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
              ],
              Text(
                'Identity Fingerprint',
                style: context.textTheme.titleMedium,
              ),
              SizedBox(height: tokens.spaceSm),
              IdentityFingerprintCard(
                publicKeyHex: controller.myIdentityPublicKeyHex ?? '',
              ),
              SizedBox(height: tokens.spaceXl),
              Text(
                'Verified Contacts',
                style: context.textTheme.titleMedium,
              ),
              SizedBox(height: tokens.spaceSm),
              if (_loadingContacts)
                const Center(child: CircularProgressIndicator())
              else
                TrustedContactsSection(
                  contacts: _contacts,
                  onReconnect: (c) {
                    if (widget.onReconnectContact != null) {
                      widget.onReconnectContact!(c);
                    }
                  },
                  onRemove: _removeContact,
                ),
              SizedBox(height: tokens.spaceXl),
              Text('Appearance', style: context.textTheme.titleMedium),
              SizedBox(height: tokens.spaceSm),
              const ThemePickerCard(),
              SizedBox(height: tokens.spaceXl),
              Text(
                'Cryptographic Architecture',
                style: context.textTheme.titleMedium,
              ),
              SizedBox(height: tokens.spaceSm),
              EnclineCard(
                child: Column(
                  children: [
                    _ProtocolRow(
                      label: 'Key Agreement',
                      value: 'X25519 ECDH',
                    ),
                    const Divider(),
                    _ProtocolRow(
                      label: 'Message AEAD',
                      value: 'ChaCha20-Poly1305',
                    ),
                    const Divider(),
                    _ProtocolRow(
                      label: 'Identity Signatures',
                      value: 'Ed25519',
                    ),
                    const Divider(),
                    _ProtocolRow(
                      label: 'Transport',
                      value: 'WebRTC P2P + Encrypted Relay',
                    ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spaceXl),
              EnclineCard(
                backgroundColor: tokens.keyMismatchBg,
                borderColor: tokens.keyMismatchBorder,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.cleaning_services_outlined,
                            color: colors.error, size: 20),
                        SizedBox(width: tokens.spaceSm),
                        Expanded(
                          child: Text(
                            'Danger Zone',
                            style: context.textTheme.titleMedium?.copyWith(
                              color: tokens.keyMismatch,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: tokens.spaceSm),
                    Text(
                      'Shred all local messages, rooms, contacts, and regenerate a fresh device identity.',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: tokens.keyMismatch,
                      ),
                    ),
                    SizedBox(height: tokens.spaceMd),
                    SizedBox(
                      width: double.infinity,
                      child: EnclineDangerButton(
                        label: 'Wipe All Local Data',
                        icon: Icons.delete_forever_outlined,
                        filled: true,
                        onPressed: _wipeAllData,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.isEmbedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Security Center')),
      body: SafeArea(child: content),
    );
  }
}

class _ProtocolRow extends StatelessWidget {
  final String label;
  final String value;

  const _ProtocolRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.spaceSm),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: tokens.spaceMd,
          runSpacing: tokens.spaceXs,
          children: [
            Text(label, style: context.textTheme.bodyMedium),
            Text(
              value,
              style: tokens.monoStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
