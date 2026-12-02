import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';
import '../../widgets/ui/encline_input.dart';
import '../../widgets/ui/encline_sheet.dart';

class SafetyNumberScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onBack;

  const SafetyNumberScreen({
    super.key,
    this.isEmbedded = false,
    this.onBack,
  });

  @override
  State<SafetyNumberScreen> createState() => _SafetyNumberScreenState();
}

class _SafetyNumberScreenState extends State<SafetyNumberScreen> {
  final TextEditingController _nicknameController = TextEditingController();
  String? _safetyDigits;
  String? _qrPayload;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _computeFingerprints());
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _computeFingerprints() async {
    final room = context.read<RoomSessionController>().activeRoom;
    if (room == null || room.peerEd25519PublicKeyHex == null) return;

    final digits = await SafetyNumber.computeNumericCode(
      room.myEd25519PublicKeyHex,
      room.peerEd25519PublicKeyHex!,
    );
    final qr = await SafetyNumber.buildQrPayload(
      room.myEd25519PublicKeyHex,
      room.peerEd25519PublicKeyHex!,
    );
    if (mounted) {
      setState(() {
        _safetyDigits = digits;
        _qrPayload = qr;
      });
    }
  }

  Future<void> _scanAndCompare(RoomSessionController controller) async {
    final room = controller.activeRoom;
    if (room == null || room.peerEd25519PublicKeyHex == null) return;

    if (!kIsWeb) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera permission is needed to scan peer QR codes.'),
          ),
        );
        return;
      }
    }

    if (!mounted) return;
    final scanner = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );

    final scanned = await showEnclineModalSheet<String>(
      context: context,
      builder: (ctx) => EnclineSheetScaffold(
        title: 'Scan Peer Safety QR',
        trailing: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close',
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(ctx.tokens.radiusMd),
              child: SizedBox(
                height: 260,
                width: double.infinity,
                child: MobileScanner(
                  controller: scanner,
                  onDetect: (capture) {
                    for (final barcode in capture.barcodes) {
                      final val = barcode.rawValue;
                      if (val != null && val.trim().isNotEmpty) {
                        Navigator.of(ctx).pop(val.trim());
                        break;
                      }
                    }
                  },
                ),
              ),
            ),
            SizedBox(height: ctx.tokens.spaceMd),
            Text(
              'Scan the Safety Number QR shown on your peer\'s device.',
              style: ctx.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );

    await scanner.dispose();

    if (scanned == null || !mounted) return;

    final matches = await SafetyNumber.verifyQrPayload(
      scanned,
      room.myEd25519PublicKeyHex,
      room.peerEd25519PublicKeyHex!,
    );

    if (!mounted) return;
    if (matches) {
      controller.markSafetyVerified();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Safety QR matched! Peer identity verified.'),
        ),
      );
    } else {
      controller.flagSafetyMismatch();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Safety QR mismatch! Connection may be intercepted.'),
        ),
      );
    }
  }

  Future<void> _trustPeer(RoomSessionController controller) async {
    final name = _nicknameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a nickname for this contact.')),
      );
      return;
    }
    await controller.trustActivePeer(name);
    _nicknameController.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Pinned '$name' as a trusted contact.")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RoomSessionController>();
    final room = controller.activeRoom;
    final tokens = context.tokens;
    final colors = context.colors;

    final content = SingleChildScrollView(
      padding: EdgeInsets.all(tokens.spaceXl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isEmbedded) ...[
                Row(
                  children: [
                    if (widget.onBack != null)
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Back to chat',
                        onPressed: widget.onBack,
                      ),
                    Expanded(
                      child: Text(
                        'Safety Number & Fingerprint',
                        style: context.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
              ],
              if (room == null || room.peerEd25519PublicKeyHex == null)
                EnclineCard(
                  child: Text(
                    'Connect with a peer first to compare safety numbers.',
                    style: context.textTheme.bodyMedium,
                  ),
                )
              else ...[
                // Visual chain-link pairing motif
                EnclineCard(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IdenticonWidget(
                            publicKeyHex: room.myEd25519PublicKeyHex,
                            size: 48,
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: tokens.spaceMd,
                            ),
                            child: Icon(
                              Icons.link,
                              color: controller.isKeyMismatch
                                  ? tokens.keyMismatch
                                  : colors.primary,
                              size: 28,
                            ),
                          ),
                          IdenticonWidget(
                            publicKeyHex: room.peerEd25519PublicKeyHex!,
                            size: 48,
                          ),
                        ],
                      ),
                      SizedBox(height: tokens.spaceMd),
                      EnclineStatusBadge(
                        label: controller.isKeyMismatch
                            ? 'Identity Key Mismatch'
                            : (controller.isSafetyVerified
                                ? 'Safety Number Verified'
                                : 'Unverified — Compare Below'),
                        icon: controller.isKeyMismatch
                            ? Icons.warning_amber_rounded
                            : (controller.isSafetyVerified
                                ? Icons.verified
                                : Icons.gpp_maybe_outlined),
                        tone: controller.isKeyMismatch
                            ? EnclineBadgeTone.mismatch
                            : (controller.isSafetyVerified
                                ? EnclineBadgeTone.verified
                                : EnclineBadgeTone.unverified),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      if (_qrPayload != null)
                        Semantics(
                          label: 'Safety verification QR code',
                          child: Container(
                            padding: EdgeInsets.all(tokens.spaceMd),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(tokens.radiusMd),
                              border: Border.all(
                                color: tokens.borderSubtle,
                                width: 1,
                              ),
                            ),
                            child: QrImageView(
                              data: _qrPayload!,
                              version: QrVersions.auto,
                              size: 176,
                              backgroundColor: Colors.white,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                      SizedBox(height: tokens.spaceLg),
                      Text(
                        '60-Digit Safety Number',
                        style: context.textTheme.labelMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(tokens.spaceMd),
                        decoration: BoxDecoration(
                          color: tokens.surfaceSubtle,
                          borderRadius:
                              BorderRadius.circular(tokens.radiusMd),
                          border: Border.all(
                            color: tokens.borderSubtle,
                            width: 1,
                          ),
                        ),
                        child: SelectableText(
                          _safetyDigits ?? 'Computing...',
                          textAlign: TextAlign.center,
                          style: tokens.monoStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            height: 1.6,
                          ),
                        ),
                      ),
                      SizedBox(height: tokens.spaceMd),
                      Text(
                        'Because initial keys pass through the relay, compare these digits or scan each other\'s QR code out-of-band to confirm no intermediary altered your keys.',
                        textAlign: TextAlign.center,
                        style: context.textTheme.bodySmall,
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Wrap(
                        spacing: tokens.spaceMd,
                        runSpacing: tokens.spaceSm,
                        alignment: WrapAlignment.center,
                        children: [
                          EnclineSecondaryButton(
                            label: 'Copy Digits',
                            icon: Icons.copy,
                            onPressed: _safetyDigits == null
                                ? null
                                : () {
                                    Clipboard.setData(
                                      ClipboardData(text: _safetyDigits!),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Safety number copied.'),
                                      ),
                                    );
                                  },
                          ),
                          EnclinePrimaryButton(
                            label: 'Scan Peer QR',
                            icon: Icons.qr_code_scanner,
                            onPressed: () => _scanAndCompare(controller),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                EnclineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ed25519 Key Fingerprints',
                        style: context.textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceMd),
                      _FingerprintBlock(
                        label: 'Your Identity Key',
                        fingerprint: SafetyNumber.formatFingerprint(
                          room.myEd25519PublicKeyHex,
                        ),
                      ),
                      SizedBox(height: tokens.spaceMd),
                      _FingerprintBlock(
                        label: 'Peer Identity Key',
                        fingerprint: SafetyNumber.formatFingerprint(
                          room.peerEd25519PublicKeyHex!,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                EnclineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.matchedContactName != null
                            ? 'Trusted as ${controller.matchedContactName}'
                            : 'Pin Peer as Trusted Contact',
                        style: context.textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      if (controller.matchedContactName == null) ...[
                        EnclineTextField(
                          controller: _nicknameController,
                          label: 'Contact nickname',
                          hintText: 'e.g. Alice',
                          prefixIcon: Icons.person_outline,
                        ),
                        SizedBox(height: tokens.spaceMd),
                        EnclinePrimaryButton(
                          label: 'Confirm Match & Trust Peer',
                          icon: Icons.verified_user_outlined,
                          onPressed: () => _trustPeer(controller),
                        ),
                      ] else ...[
                        EnclineSecondaryButton(
                          label: 'Confirm Safety Number Match',
                          icon: Icons.check,
                          onPressed: () {
                            controller.markSafetyVerified();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Safety number verified.'),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (widget.isEmbedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Safety Number')),
      body: SafeArea(child: content),
    );
  }
}

class _FingerprintBlock extends StatelessWidget {
  final String label;
  final String fingerprint;

  const _FingerprintBlock({
    required this.label,
    required this.fingerprint,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.textTheme.labelMedium),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(tokens.spaceSm),
          decoration: BoxDecoration(
            color: tokens.surfaceSubtle,
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: SelectableText(
            fingerprint,
            style: tokens.monoStyle(
              fontSize: 12,
              color: tokens.textSecondary,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
