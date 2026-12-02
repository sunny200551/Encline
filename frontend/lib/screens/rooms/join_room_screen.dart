import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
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
import '../../widgets/ui/encline_sheet.dart';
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
  final FocusNode _inputFocusNode = FocusNode();
  bool _isProcessing = false;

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
    _inputFocusNode.dispose();
    super.dispose();
  }

  Future<void> _openFullScreenScanner() async {
    if (!kIsWeb) {
      var status = await Permission.camera.status;
      if (status.isDenied) {
        status = await Permission.camera.request();
      }

      if (status.isPermanentlyDenied || status.isRestricted) {
        if (!mounted) return;
        await _showCameraSettingsSheet();
        return;
      }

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

    if (!mounted) return;
    final scannedRoomId = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const _FullScreenQrScanner(),
      ),
    );

    if (!mounted) return;
    if (scannedRoomId == '__MANUAL__') {
      _inputFocusNode.requestFocus();
      return;
    }
    if (scannedRoomId != null && scannedRoomId.isNotEmpty) {
      _inputController.text = scannedRoomId;
      await _processRoomInput(scannedRoomId);
    }
  }

  Future<void> _showCameraSettingsSheet() {
    return showEnclineModalSheet<void>(
      context: context,
      builder: (ctx) {
        final tokens = ctx.tokens;
        return EnclineSheetScaffold(
          title: 'Camera Access Disabled',
          trailing: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Close',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Camera permission was permanently denied. Open system settings to allow camera access for QR scanning, or enter the room ID manually.',
                style: tokens.bodyStyle(color: tokens.text2),
              ),
              SizedBox(height: tokens.spaceLg),
              EnclinePrimaryButton(
                label: 'Open settings',
                icon: Icons.settings_outlined,
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await openAppSettings();
                },
              ),
              SizedBox(height: tokens.spaceSm),
              EnclineSecondaryButton(
                label: 'Enter code manually',
                icon: Icons.keyboard_outlined,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _inputFocusNode.requestFocus();
                },
              ),
            ],
          ),
        );
      },
    );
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
                        style: tokens.titleStyle().copyWith(fontSize: 18),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
              ],
              _JoinStepperHeader(currentStep: currentStep),
              SizedBox(height: tokens.spaceXl),
              if (!_isProcessing)
                EnclineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Enter room ID or invite link',
                        style: tokens.titleStyle(),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Only the room ID is read from links or QR codes.',
                        style: tokens.bodyStyle(color: tokens.text2),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Focus(
                        focusNode: _inputFocusNode,
                        child: EnclineTextField(
                          controller: _inputController,
                          label: 'Room ID or link',
                          hintText: 'ABC123 or invite link',
                          monospace: true,
                          prefixIcon: Icons.vpn_key_outlined,
                          textCapitalization: TextCapitalization.characters,
                          onSubmitted: _processRoomInput,
                        ),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Row(
                        children: [
                          Expanded(
                            child: EnclineSecondaryButton(
                              label: 'Scan QR',
                              icon: Icons.qr_code_scanner,
                              onPressed: _openFullScreenScanner,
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
                )
              else
                EnclineCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: tokens.spaceXl),
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: colors.primary),
                        SizedBox(height: tokens.spaceLg),
                        Text(
                          'Connecting & negotiating keys',
                          style: tokens.titleStyle(),
                        ),
                        SizedBox(height: tokens.spaceXs),
                        Text(
                          'Performing X25519 key agreement and Ed25519 signature check...',
                          textAlign: TextAlign.center,
                          style: tokens.bodyStyle(color: tokens.text2),
                        ),
                      ],
                    ),
                  ),
                ),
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

class _FullScreenQrScanner extends StatefulWidget {
  const _FullScreenQrScanner();

  @override
  State<_FullScreenQrScanner> createState() => _FullScreenQrScannerState();
}

class _FullScreenQrScannerState extends State<_FullScreenQrScanner>
    with WidgetsBindingObserver {
  late final MobileScannerController _controller;
  final ImagePicker _imagePicker = ImagePicker();
  DateTime? _lastDetectAt;
  bool _handledMatch = false;
  bool _analyzingGallery = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
      autoStart: false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startScanner();
    });
  }

  Future<void> _startScanner() async {
    if (!mounted || _handledMatch) return;
    try {
      await _controller.start();
    } on MobileScannerException catch (e) {
      AppLogger.warn('Scanner start exception: ${e.errorCode.name}');
    } catch (e) {
      AppLogger.warn('Scanner start failed (${e.runtimeType})');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_handledMatch) {
          unawaited(_startScanner());
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(_controller.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _handleCapture(BarcodeCapture capture) async {
    if (_handledMatch) return;
    final now = DateTime.now();
    if (_lastDetectAt != null &&
        now.difference(_lastDetectAt!) < const Duration(milliseconds: 800)) {
      return;
    }

    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;
      final roomId = AppNavigationState.extractRoomId(raw);
      if (roomId == null) {
        _lastDetectAt = now;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('QR code does not contain an Encline room ID.'),
            ),
          );
        }
        return;
      }

      _handledMatch = true;
      _lastDetectAt = now;
      if (!kIsWeb) {
        await HapticFeedback.mediumImpact();
      }
      await _controller.stop();
      if (!mounted) return;
      Navigator.of(context).pop(roomId);
      return;
    }
  }

  Future<void> _pickFromGallery() async {
    if (_analyzingGallery || _handledMatch) return;
    setState(() => _analyzingGallery = true);
    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final capture = await _controller.analyzeImage(picked.path);
      if (!mounted) return;
      if (capture != null && capture.barcodes.isNotEmpty) {
        await _handleCapture(capture);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No valid Encline QR code found in that image.'),
          ),
        );
      }
    } catch (e) {
      AppLogger.warn('Gallery QR analysis failed');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read QR from selected image.')),
      );
    } finally {
      if (mounted) {
        setState(() => _analyzingGallery = false);
      }
    }
  }

  String _readableScannerError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Camera permission was denied. Enable it in system settings or pick a QR image from gallery.';
      case MobileScannerErrorCode.unsupported:
        return 'Live camera scanning is unavailable on this device. Pick a QR image or enter the room ID manually.';
      case MobileScannerErrorCode.controllerUninitialized:
      case MobileScannerErrorCode.controllerInitializing:
      case MobileScannerErrorCode.controllerNotAttached:
      case MobileScannerErrorCode.controllerDisposed:
      case MobileScannerErrorCode.controllerAlreadyInitialized:
      case MobileScannerErrorCode.genericError:
        return 'Unable to start camera preview. Try again, pick from gallery, or enter the room ID manually.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _handleCapture,
            errorBuilder: (context, error) {
              return Container(
                color: tokens.bg,
                padding: EdgeInsets.all(tokens.spaceLg),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.videocam_off_outlined,
                          size: 40,
                          color: tokens.keyMismatch,
                        ),
                        SizedBox(height: tokens.spaceMd),
                        Text(
                          'Camera Unavailable',
                          style: tokens.titleStyle(),
                        ),
                        SizedBox(height: tokens.spaceSm),
                        Text(
                          _readableScannerError(error),
                          textAlign: TextAlign.center,
                          style: tokens.bodyStyle(color: tokens.text2),
                        ),
                        SizedBox(height: tokens.spaceLg),
                        if (error.errorCode ==
                            MobileScannerErrorCode.permissionDenied) ...[
                          EnclinePrimaryButton(
                            label: 'Open settings',
                            icon: Icons.settings_outlined,
                            onPressed: openAppSettings,
                          ),
                          SizedBox(height: tokens.spaceSm),
                        ],
                        EnclineSecondaryButton(
                          label: 'Retry camera',
                          icon: Icons.refresh,
                          onPressed: _startScanner,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
            overlayBuilder: (context, constraints) {
              return CustomPaint(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                painter: _CornerBracketPainter(color: tokens.accentText),
              );
            },
          ),
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.spaceMd,
                    vertical: tokens.spaceSm,
                  ),
                  child: Row(
                    children: [
                      _ScannerCircleButton(
                        icon: Icons.close,
                        tooltip: 'Close scanner',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      ValueListenableBuilder<MobileScannerState>(
                        valueListenable: _controller,
                        builder: (context, state, _) {
                          final available =
                              state.torchState != TorchState.unavailable;
                          final torchOn = state.torchState == TorchState.on;
                          if (!available) return const SizedBox.shrink();
                          return _ScannerCircleButton(
                            icon: torchOn
                                ? Icons.flashlight_on
                                : Icons.flashlight_off_outlined,
                            tooltip: torchOn ? 'Turn torch off' : 'Turn torch on',
                            onPressed: _controller.toggleTorch,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Container(
                  margin: EdgeInsets.all(tokens.spaceMd),
                  padding: EdgeInsets.all(tokens.spaceMd),
                  decoration: BoxDecoration(
                    color: tokens.surface1,
                    borderRadius: BorderRadius.circular(tokens.radiusLg),
                    border: Border.all(color: tokens.borderStrong, width: 1),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Align the peer\'s room QR code inside the brackets.',
                        textAlign: TextAlign.center,
                        style: tokens.bodyStyle(color: tokens.text2),
                      ),
                      SizedBox(height: tokens.spaceMd),
                      Row(
                        children: [
                          Expanded(
                            child: EnclineSecondaryButton(
                              label: _analyzingGallery
                                  ? 'Reading...'
                                  : 'Pick from gallery',
                              icon: Icons.photo_library_outlined,
                              isLoading: _analyzingGallery,
                              onPressed:
                                  _analyzingGallery ? null : _pickFromGallery,
                            ),
                          ),
                          SizedBox(width: tokens.spaceSm),
                          Expanded(
                            child: EnclineSecondaryButton(
                              label: 'Enter code manually',
                              icon: Icons.keyboard_outlined,
                              onPressed: () =>
                                  Navigator.of(context).pop('__MANUAL__'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ScannerCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, color: tokens.text1),
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        backgroundColor: WidgetStatePropertyAll(tokens.surface1),
        side: WidgetStatePropertyAll(
          BorderSide(color: tokens.borderStrong, width: 1),
        ),
        shape: const WidgetStatePropertyAll(CircleBorder()),
      ),
    );
  }
}

class _CornerBracketPainter extends CustomPainter {
  final Color color;
  _CornerBracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final boxSize = (size.shortestSide * 0.62).clamp(180.0, 280.0);
    final left = (size.width - boxSize) / 2;
    final top = (size.height - boxSize) / 2 - 24;
    final right = left + boxSize;
    final bottom = top + boxSize;
    const cornerLen = 28.0;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.square;

    // Top-left
    canvas.drawLine(Offset(left, top + cornerLen), Offset(left, top), paint);
    canvas.drawLine(Offset(left, top), Offset(left + cornerLen, top), paint);

    // Top-right
    canvas.drawLine(Offset(right - cornerLen, top), Offset(right, top), paint);
    canvas.drawLine(Offset(right, top), Offset(right, top + cornerLen), paint);

    // Bottom-left
    canvas.drawLine(
      Offset(left, bottom - cornerLen),
      Offset(left, bottom),
      paint,
    );
    canvas.drawLine(
      Offset(left, bottom),
      Offset(left + cornerLen, bottom),
      paint,
    );

    // Bottom-right
    canvas.drawLine(
      Offset(right - cornerLen, bottom),
      Offset(right, bottom),
      paint,
    );
    canvas.drawLine(
      Offset(right, bottom - cornerLen),
      Offset(right, bottom),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter oldDelegate) =>
      oldDelegate.color != color;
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
                  color: (active || done) ? colors.primary : tokens.surface2,
                  border: Border.all(
                    color: (active || done) ? colors.primary : tokens.border,
                  ),
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        (active || done) ? colors.onPrimary : tokens.textSecondary,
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
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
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
