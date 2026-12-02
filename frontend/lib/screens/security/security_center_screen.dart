import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../core/update_service.dart';
import '../../models/trusted_contact.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_pulse.dart';
import '../../widgets/ui/encline_sheet.dart';
import 'identity_fingerprint_card.dart';
import 'theme_picker_card.dart';
import 'trusted_contacts_section.dart';

class SecurityCenterScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onBack;
  final ValueChanged<TrustedContact>? onReconnectContact;
  final Future<void> Function(BuildContext context)? onCheckForUpdates;

  const SecurityCenterScreen({
    super.key,
    this.isEmbedded = false,
    this.onBack,
    this.onReconnectContact,
    this.onCheckForUpdates,
  });

  @override
  State<SecurityCenterScreen> createState() => _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends State<SecurityCenterScreen> {
  List<TrustedContact> _contacts = [];
  bool _loadingContacts = true;
  String _versionLabel = 'Loading...';
  bool _checkingUpdates = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final controller = context.read<RoomSessionController>();
    await controller.getOrCreateIdentityPublicKeyHex();
    final contacts = await controller.storage.getTrustedContacts();
    var versionText = '1.0.2 (build 5)';
    try {
      final info = await PackageInfo.fromPlatform()
          .timeout(const Duration(milliseconds: 500));
      if (info.version.isNotEmpty) {
        versionText = info.buildNumber.isNotEmpty
            ? '${info.version} (${info.buildNumber})'
            : info.version;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _contacts = contacts;
        _versionLabel = versionText;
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
    final confirm = await showEnclineModalSheet<bool>(
      context: context,
      builder: (ctx) {
        final tokens = ctx.tokens;
        return EnclineSheetScaffold(
          title: 'Wipe All Local Data?',
          trailing: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel',
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'This will permanently shred local message logs, recent rooms, trusted contacts, and device identity keys. This cannot be undone.',
                style: tokens.bodyStyle(color: tokens.text2),
              ),
              SizedBox(height: tokens.spaceLg),
              EnclineDangerButton(
                label: 'Shred Everything',
                icon: Icons.delete_forever_outlined,
                filled: true,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
              SizedBox(height: tokens.spaceSm),
              EnclineSecondaryButton(
                label: 'Cancel',
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ],
          ),
        );
      },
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

  Future<void> _runUpdateCheck() async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);
    try {
      if (widget.onCheckForUpdates != null) {
        await widget.onCheckForUpdates!(context);
      } else {
        await UpdateService.checkForUpdates(context, force: true);
      }
    } finally {
      if (mounted) {
        setState(() => _checkingUpdates = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RoomSessionController>();
    final tokens = context.tokens;

    final content = SingleChildScrollView(
      padding: EdgeInsets.all(tokens.spaceLg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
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
                        style: tokens.displayStyle().copyWith(fontSize: 22),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
              ],
              _SectionHeader(title: 'Identity Fingerprint'),
              SizedBox(height: tokens.spaceSm),
              IdentityFingerprintCard(
                publicKeyHex: controller.myIdentityPublicKeyHex ?? '',
              ),
              SizedBox(height: tokens.spaceLg),
              const Divider(),
              SizedBox(height: tokens.spaceLg),
              _SectionHeader(title: 'Verified Contacts'),
              SizedBox(height: tokens.spaceSm),
              if (_loadingContacts)
                const EnclinePulseBox(height: 64)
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
              SizedBox(height: tokens.spaceLg),
              const Divider(),
              SizedBox(height: tokens.spaceLg),
              _SectionHeader(title: 'Appearance'),
              SizedBox(height: tokens.spaceSm),
              const ThemePickerCard(),
              SizedBox(height: tokens.spaceLg),
              const Divider(),
              SizedBox(height: tokens.spaceLg),
              _SectionHeader(title: 'Cryptographic Architecture'),
              SizedBox(height: tokens.spaceSm),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spaceMd,
                  vertical: tokens.spaceSm,
                ),
                decoration: BoxDecoration(
                  color: tokens.surface1,
                  borderRadius: BorderRadius.circular(tokens.radiusLg),
                  border: Border.all(color: tokens.border, width: 1),
                ),
                child: Column(
                  children: [
                    const _ProtocolRow(
                      label: 'Key Agreement',
                      value: 'X25519 ECDH',
                    ),
                    const Divider(),
                    const _ProtocolRow(
                      label: 'Message AEAD',
                      value: 'ChaCha20-Poly1305',
                    ),
                    const Divider(),
                    const _ProtocolRow(
                      label: 'Identity Signatures',
                      value: 'Ed25519',
                    ),
                    const Divider(),
                    const _ProtocolRow(
                      label: 'Transport',
                      value: 'WebRTC P2P + Encrypted Relay',
                    ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spaceLg),
              const Divider(),
              SizedBox(height: tokens.spaceLg),
              _SectionHeader(title: 'About'),
              SizedBox(height: tokens.spaceSm),
              Container(
                padding: EdgeInsets.all(tokens.spaceMd),
                decoration: BoxDecoration(
                  color: tokens.surface1,
                  borderRadius: BorderRadius.circular(tokens.radiusLg),
                  border: Border.all(color: tokens.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProtocolRow(
                      label: 'Version',
                      value: _versionLabel,
                    ),
                    SizedBox(height: tokens.spaceSm + 4),
                    EnclineSecondaryButton(
                      label: _checkingUpdates ? 'Checking...' : 'Check for updates',
                      icon: Icons.system_update_outlined,
                      isLoading: _checkingUpdates,
                      onPressed: _checkingUpdates ? null : _runUpdateCheck,
                    ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spaceLg),
              const Divider(),
              SizedBox(height: tokens.spaceLg),
              Container(
                padding: EdgeInsets.all(tokens.spaceMd),
                decoration: BoxDecoration(
                  color: tokens.surface1,
                  borderRadius: BorderRadius.circular(tokens.radiusLg),
                  border: Border.all(color: tokens.keyMismatchBorder, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.cleaning_services_outlined,
                          color: tokens.keyMismatch,
                          size: 20,
                        ),
                        SizedBox(width: tokens.spaceSm),
                        Expanded(
                          child: Text(
                            'Danger Zone',
                            style: tokens.titleStyle(color: tokens.keyMismatch),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: tokens.spaceSm),
                    Text(
                      'Shred all local messages, rooms, contacts, and regenerate a fresh device identity.',
                      style: tokens.bodyStyle(color: tokens.text2),
                    ),
                    SizedBox(height: tokens.spaceMd),
                    SizedBox(
                      width: double.infinity,
                      child: EnclineDangerButton(
                        label: 'Wipe All Local Data',
                        icon: Icons.delete_forever_outlined,
                        filled: false,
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

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: context.tokens.titleStyle(),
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
      padding: EdgeInsets.symmetric(vertical: tokens.spaceSm + 2),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: tokens.spaceMd,
          runSpacing: tokens.spaceXs,
          children: [
            Text(label, style: tokens.bodyStyle(color: tokens.text2)),
            Text(
              value,
              style: tokens.monoStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
