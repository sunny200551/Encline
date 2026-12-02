import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/room_session_controller.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_input.dart';
import '../../widgets/ui/encline_sheet.dart';

Future<void> showReconnectionSetupSheet({
  required BuildContext context,
  required RoomSessionController controller,
}) {
  return showEnclineModalSheet<void>(
    context: context,
    builder: (ctx) => _ReconnectionSetupContent(controller: controller),
  );
}

class _ReconnectionSetupContent extends StatefulWidget {
  final RoomSessionController controller;

  const _ReconnectionSetupContent({required this.controller});

  @override
  State<_ReconnectionSetupContent> createState() =>
      _ReconnectionSetupContentState();
}

class _ReconnectionSetupContentState extends State<_ReconnectionSetupContent> {
  late final TextEditingController _passcodeController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final randomCode = (100000 + Random.secure().nextInt(900000)).toString();
    _passcodeController = TextEditingController(text: randomCode);
  }

  @override
  void dispose() {
    _passcodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _passcodeController.text.trim().toUpperCase();
    if (code.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passcode must be at least 4 characters.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final response = await widget.controller.registerReconnection(code);
    if (!mounted) return;
    Navigator.of(context).pop();

    if (response['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reconnection passcode registered. Waiting for peer...'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not register passcode: ${response['error'] ?? 'Unknown error'}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return EnclineSheetScaffold(
      title: 'Setup Reconnection Passcode',
      trailing: IconButton(
        icon: const Icon(Icons.close),
        tooltip: 'Close',
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Share this passcode with your peer while inside this room. Both devices must submit the same code so either side can reconnect later without exchanging new room IDs.',
            style: context.textTheme.bodyMedium,
          ),
          SizedBox(height: tokens.spaceLg),
          EnclineTextField(
            controller: _passcodeController,
            label: 'Shared passcode',
            hintText: '6-16 characters',
            monospace: true,
            maxLength: 16,
            prefixIcon: Icons.lock_outline,
            textCapitalization: TextCapitalization.characters,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.copy, size: 20),
                  tooltip: 'Copy passcode',
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: _passcodeController.text.trim()),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Passcode copied.')),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.paste, size: 20),
                  tooltip: 'Paste passcode',
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) {
                      _passcodeController.text =
                          data!.text!.trim().toUpperCase();
                    }
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.spaceLg),
          Row(
            children: [
              Expanded(
                child: EnclineSecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              SizedBox(width: tokens.spaceMd),
              Expanded(
                child: EnclinePrimaryButton(
                  label: 'Register',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
