import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../core/app_logger.dart';
import '../../core/navigation_state.dart';
import '../../core/room_session_controller.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_input.dart';
import '../chat/chat_screen.dart';

class JoinRoomScreen extends StatefulWidget {
  final String? initialCodeOrLink;
  final bool isEmbedded;
  final VoidCallback? onCancel;
  final VoidCallback? onJoined;

  const JoinRoomScreen({
    super.key,
    this.initialCodeOrLink,
    this.isEmbedded = false,
    this.onCancel,
    this.onJoined,
  });

  @override
  State<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends State<JoinRoomScreen> {
  final TextEditingController _inputController = TextEditingController();
  MobileScannerController? _scannerController;

  bool _isProcessing = false;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCodeOrLink != null &&
        widget.initialCodeOrLink!.trim().isNotEmpty) {
      final parsedRoom =
          AppNavigationState.extractRoomId(widget.initialCodeOrLink!);
      _inputController.text = parsedRoom ?? widget.initialCodeOrLink!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processRoomInput(_inputController.text);
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scannerController?.dispose();
    super.dispose();
  }

  Future<void> _toggleScanner() async {
    if (_isScanning) {
      await _scannerController?.stop();
      setState(() => _isScanning = false);
      return;
    }

    if (!kIsWeb) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera permission is required to scan QR codes.'),
          ),
        );
        return;
      }
    }

    _scannerController ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      autoStart: false,
    );

    setState(() => _isScanning = true);
    await _scannerController!.start();
  }

  Future<void> _processRoomInput(String rawInput) async {
    if (_isProcessing) return;

    final roomId = AppNavigationState.extractRoomId(rawInput);
    if (roomId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid 6/10-character room ID or invite link.',
          ),
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    await _scannerController?.stop();
    if (mounted) {
      setState(() => _isScanning = false);
    }

    try {
      if (!mounted) return;
      final controller = context.read<RoomSessionController>();
      await controller.joinRoom(roomId: roomId);

      if (!mounted) return;
      if (controller.status == SessionStatus.handshakeComplete &&
          controller.activeRoom != null) {
        if (widget.onJoined != null) {
          widget.onJoined!();
        } else if (!widget.isEmbedded) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const ChatScreen()),
          );
        }
      } else {
        throw Exception(
          controller.errorMessage ?? 'Unable to complete handshake.',
        );
      }
    } catch (e) {
      AppLogger.warn('Room join failed');
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not join room: ${e.toString().replaceAll('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    final currentStep = _isProcessing ? 1 : 0;

    final body = SingleChildScrollView(
      padding: EdgeInsets.all(tokens.spaceXl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isEmbedded) ...[
                Row(
                  children: [
                    if (widget.onCancel != null)
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Back',
                        onPressed: widget.onCancel,
                      ),
                    Expanded(
                      child: Text(
                        'Join Private Room',
                        style: context.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
              ],
              _JoinStepperHeader(currentStep: currentStep),
              SizedBox(height: tokens.spaceXl),
              if (!_isProcessing) ...[
                EnclineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Enter room ID or invite link',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Only the room ID is read from links or QR codes. Connection always uses your configured trusted relay.',
                        style: context.textTheme.bodySmall,
                      ),
                      SizedBox(height: tokens.spaceLg),
                      EnclineTextField(
                        controller: _inputController,
                        label: 'Room ID or link',
                        hintText: 'ABC123 or invite link',
                        monospace: true,
                        prefixIcon: Icons.vpn_key_outlined,
                        textCapitalization: TextCapitalization.characters,
                        onSubmitted: _processRoomInput,
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Row(
                        children: [
                          Expanded(
                            child: EnclineSecondaryButton(
                              label: _isScanning ? 'Stop Scanner' : 'Scan QR',
                              icon: _isScanning
                                  ? Icons.videocam_off_outlined
                                  : Icons.qr_code_scanner,
                              onPressed: _toggleScanner,
                            ),
                          ),
                          SizedBox(width: tokens.spaceMd),
                          Expanded(
                            child: EnclinePrimaryButton(
                              label: 'Connect',
                              icon: Icons.login_outlined,
                              onPressed: () =>
                                  _processRoomInput(_inputController.text),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_isScanning && _scannerController != null) ...[
                  SizedBox(height: tokens.spaceLg),
                  EnclineCard(
                    padding: EdgeInsets.all(tokens.spaceSm),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(tokens.radiusMd),
                          child: SizedBox(
                            height: 260,
                            width: double.infinity,
                            child: MobileScanner(
                              controller: _scannerController!,
                              onDetect: (capture) {
                                for (final barcode in capture.barcodes) {
                                  final raw = barcode.rawValue;
                                  if (raw != null && raw.trim().isNotEmpty) {
                                    _inputController.text =
                                        AppNavigationState.extractRoomId(raw) ??
                                            raw;
                                    _processRoomInput(raw);
                                    break;
                                  }
                                }
                              },
                            ),
                          ),
                        ),
                        SizedBox(height: tokens.spaceSm),
                        Text(
                          'Point your camera at the peer\'s room QR code.',
                          style: context.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ] else ...[
                EnclineCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: tokens.spaceXl),
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: colors.primary),
                        SizedBox(height: tokens.spaceLg),
                        Text(
                          'Connecting & negotiating keys',
                          style: context.textTheme.titleMedium,
                        ),
                        SizedBox(height: tokens.spaceXs),
                        Text(
                          'Performing X25519 key agreement and Ed25519 signature check...',
                          textAlign: TextAlign.center,
                          style: context.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (widget.isEmbedded) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Join Private Room')),
      body: SafeArea(child: body),
    );
  }
}

class _JoinStepperHeader extends StatelessWidget {
  final int currentStep;
  const _JoinStepperHeader({required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;
    const steps = ['Code or QR', 'Verify & connect'];

    return Row(
      children: List.generate(steps.length, (index) {
        final active = index == currentStep;
        final done = index < currentStep;
        return Expanded(
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (active || done)
                      ? colors.primary
                      : tokens.surfaceElevated,
                  border: Border.all(
                    color: (active || done)
                        ? colors.primary
                        : tokens.borderSubtle,
                  ),
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: (active || done)
                        ? colors.onPrimary
                        : tokens.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  steps[index],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? tokens.textPrimary : tokens.textSecondary,
                  ),
                ),
              ),
              if (index < steps.length - 1)
                Expanded(
                  child: Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: tokens.borderSubtle,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}
