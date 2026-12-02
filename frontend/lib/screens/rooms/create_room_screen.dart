import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';
import '../../widgets/ui/encline_input.dart';
import '../chat/chat_screen.dart';
import 'room_share_card.dart';

class CreateRoomScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onEnterChat;
  final VoidCallback? onCancel;

  const CreateRoomScreen({
    super.key,
    this.isEmbedded = false,
    this.onEnterChat,
    this.onCancel,
  });

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  final TextEditingController _customCodeController = TextEditingController();

  int _roomExpirationIndex = 1;
  static const List<int> _roomExpirationOptions = [5, 15, 30, 60, 1440];
  static const List<String> _roomExpirationLabels = [
    '5m',
    '15m',
    '30m',
    '1h',
    '24h',
  ];

  int _messageExpirationIndex = 1;
  static const List<int> _messageExpirationOptions = [1, 5, 10, 30, 0];
  static const List<String> _messageExpirationLabels = [
    '1m',
    '5m',
    '10m',
    '30m',
    'Off',
  ];

  bool _useCustomCode = false;

  @override
  void dispose() {
    _customCodeController.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    final controller = context.read<RoomSessionController>();

    String? customId;
    if (_useCustomCode) {
      customId = _customCodeController.text.trim().toUpperCase();
      if (!RegExp(r'^[A-Z0-9]{10}$').hasMatch(customId)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Personal code must be exactly 10 letters or numbers.'),
          ),
        );
        return;
      }
    }

    await controller.createRoom(
      roomExpirationMinutes: _roomExpirationOptions[_roomExpirationIndex],
      messageExpirationMinutes:
          _messageExpirationOptions[_messageExpirationIndex],
      customRoomId: customId,
    );

    if (!mounted) return;
    if (controller.status == SessionStatus.error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(controller.errorMessage ?? 'Unable to create room.'),
        ),
      );
    }
  }

  void _enterChat() {
    if (widget.onEnterChat != null) {
      widget.onEnterChat!();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ChatScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RoomSessionController>();
    final tokens = context.tokens;
    final colors = context.colors;

    final isRoomCreated = controller.activeRoom != null &&
        (controller.status == SessionStatus.waitingForPeer ||
            controller.status == SessionStatus.negotiatingEncryption ||
            controller.status == SessionStatus.handshakeComplete);

    final isConnecting =
        controller.status == SessionStatus.connectingRelay ||
            controller.status == SessionStatus.creatingRoom;

    final currentStep = isRoomCreated ? 1 : 0;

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
                        'Create Private Room',
                        style: context.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
              ],
              _StepperHeader(
                steps: const ['Configure room', 'Share & enter'],
                currentStep: currentStep,
              ),
              SizedBox(height: tokens.spaceXl),
              if (!isRoomCreated) ...[
                EnclineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Room lifespan', style: context.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'The room automatically expires after this duration.',
                        style: context.textTheme.bodySmall,
                      ),
                      SizedBox(height: tokens.spaceMd),
                      Wrap(
                        spacing: tokens.spaceSm,
                        runSpacing: tokens.spaceSm,
                        children: List.generate(_roomExpirationLabels.length,
                            (idx) {
                          return EnclineChoiceChip(
                            label: _roomExpirationLabels[idx],
                            selected: _roomExpirationIndex == idx,
                            onSelected: () =>
                                setState(() => _roomExpirationIndex = idx),
                          );
                        }),
                      ),
                      SizedBox(height: tokens.spaceXl),
                      Text(
                        'Message self-destruct',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Messages automatically shred from local storage after this timer.',
                        style: context.textTheme.bodySmall,
                      ),
                      SizedBox(height: tokens.spaceMd),
                      Wrap(
                        spacing: tokens.spaceSm,
                        runSpacing: tokens.spaceSm,
                        children: List.generate(
                            _messageExpirationLabels.length, (idx) {
                          return EnclineChoiceChip(
                            label: _messageExpirationLabels[idx],
                            selected: _messageExpirationIndex == idx,
                            onSelected: () =>
                                setState(() => _messageExpirationIndex = idx),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                EnclineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Personal room code',
                                  style: context.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Set a custom 10-character code instead of a random 6-character ID.',
                                  style: context.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _useCustomCode,
                            activeThumbColor: colors.primary,
                            onChanged: (val) =>
                                setState(() => _useCustomCode = val),
                          ),
                        ],
                      ),
                      if (_useCustomCode) ...[
                        SizedBox(height: tokens.spaceMd),
                        EnclineTextField(
                          controller: _customCodeController,
                          label: 'Custom room code',
                          hintText: 'ENCLINE001',
                          helperText: 'Exactly 10 letters or numbers.',
                          monospace: true,
                          maxLength: 10,
                          prefixIcon: Icons.vpn_key_outlined,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[a-zA-Z0-9]'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceXl),
                EnclinePrimaryButton(
                  label: isConnecting ? 'Establishing Room...' : 'Create Room',
                  icon: Icons.add_moderator_outlined,
                  isLoading: isConnecting,
                  onPressed: _createRoom,
                ),
              ] else ...[
                RoomShareCard(
                  roomId: controller.activeRoom!.id,
                  onEnterChat: _enterChat,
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
      appBar: AppBar(title: const Text('Create Private Room')),
      body: SafeArea(child: body),
    );
  }
}

class _StepperHeader extends StatelessWidget {
  final List<String> steps;
  final int currentStep;

  const _StepperHeader({
    required this.steps,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Row(
      children: List.generate(steps.length, (index) {
        final active = index == currentStep;
        final completed = index < currentStep;
        return Expanded(
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (active || completed)
                      ? colors.primary
                      : tokens.surfaceElevated,
                  border: Border.all(
                    color: (active || completed)
                        ? colors.primary
                        : tokens.borderSubtle,
                  ),
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: (active || completed)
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
