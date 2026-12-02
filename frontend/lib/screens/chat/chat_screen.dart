import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_chip.dart';
import '../../widgets/ui/encline_input.dart';
import 'chat_header.dart';
import 'chat_input_bar.dart';
import 'chat_message_bubble.dart';
import 'key_mismatch_sheet.dart';
import 'reconnection_setup_sheet.dart';
import 'safety_number_screen.dart';

class ChatScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onOpenSafetyNumber;

  const ChatScreen({
    super.key,
    this.isEmbedded = false,
    this.onOpenSafetyNumber,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  Timer? _countdownTimer;
  Timer? _msgExpirationTimer;
  Timer? _pingTimer;
  String _timeRemainingStr = '00:00';
  bool _showTrustForm = false;
  bool _hasPopped = false;
  bool _showTelemetry = false;
  bool _mismatchSheetOpen = false;

  @override
  void initState() {
    super.initState();
    _startTimers();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _startTimers() {
    final controller = context.read<RoomSessionController>();
    final room = controller.activeRoom;
    if (room == null) return;

    _updateRemainingLabel(room.remainingSeconds);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final active = context.read<RoomSessionController>().activeRoom;
      if (active == null || active.remainingSeconds <= 0) {
        timer.cancel();
      } else {
        _updateRemainingLabel(active.remainingSeconds);
      }
    });

    if (room.messageExpirationMinutes > 0) {
      _msgExpirationTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!mounted) return;
        context
            .read<RoomSessionController>()
            .expireOldMessages(room.messageExpirationMinutes);
      });
    }

    _pingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      final ctrl = context.read<RoomSessionController>();
      if (ctrl.activeRoom != null && ctrl.activeRoom!.symmetricKey != null) {
        ctrl.sendPing();
      }
    });
  }

  void _updateRemainingLabel(int totalSec) {
    final hours = totalSec ~/ 3600;
    final minutes = (totalSec % 3600) ~/ 60;
    final seconds = totalSec % 60;
    setState(() {
      if (hours > 0) {
        _timeRemainingStr =
            '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
      } else {
        _timeRemainingStr =
            '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
      }
    });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      final duration =
          context.motionDuration(const Duration(milliseconds: 200));
      if (duration == Duration.zero) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      } else {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: duration,
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    if (!kIsWeb) {
      HapticFeedback.lightImpact();
    }
    context.read<RoomSessionController>().sendMessage(text);
    _messageController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  Future<void> _destroyRoom() async {
    final controller = context.read<RoomSessionController>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Destroy Room?'),
        content: const Text(
          'This will permanently shred local messages and close the session for both peers. This cannot be undone.',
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
            child: const Text('Shred & Destroy'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await controller.destroyActiveRoom();
      if (!mounted) return;
      if (!widget.isEmbedded) {
        _hasPopped = true;
        Navigator.of(context).pop();
      }
    }
  }

  void _openSafetyNumber() {
    if (widget.onOpenSafetyNumber != null) {
      widget.onOpenSafetyNumber!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SafetyNumberScreen()),
    );
  }

  Future<void> _saveAsTrusted(RoomSessionController controller) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    await controller.trustActivePeer(name);
    if (!mounted) return;
    setState(() {
      _showTrustForm = false;
      _nameController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Contact '$name' pinned as trusted.")),
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _msgExpirationTimer?.cancel();
    _pingTimer?.cancel();
    _messageController.dispose();
    _nameController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RoomSessionController>();
    final room = controller.activeRoom;
    final tokens = context.tokens;

    if (room == null && controller.status == SessionStatus.disconnected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_hasPopped && mounted) {
          _hasPopped = true;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(controller.errorMessage ?? 'Room terminated.'),
            ),
          );
          if (!widget.isEmbedded && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        }
      });
      return _buildEmptyState(context);
    }

    if (room == null) {
      return _buildEmptyState(context);
    }

    if (controller.isKeyMismatch && !_mismatchSheetOpen) {
      _mismatchSheetOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showKeyMismatchBlockingSheet(
          context: context,
          onDestroySession: () async {
            final navigator = Navigator.of(context);
            await controller.destroyActiveRoom();
            if (mounted && !widget.isEmbedded && navigator.canPop()) {
              navigator.pop();
            }
          },
          onInspectSafetyNumber: _openSafetyNumber,
        );
        if (mounted) {
          setState(() => _mismatchSheetOpen = false);
        }
      });
    }

    final displayName = controller.matchedContactName ?? 'Peer (${room.id})';

    final chatColumn = Column(
      children: [
        ChatHeader(
          displayName: displayName,
          controller: controller,
          roomTimeRemaining: _timeRemainingStr,
          messageExpirationMinutes: room.messageExpirationMinutes,
          showBackButton: !widget.isEmbedded,
          showTelemetry: _showTelemetry,
          onBack: () {
            _hasPopped = true;
            Navigator.of(context).pop();
          },
          onToggleTelemetry: () =>
              setState(() => _showTelemetry = !_showTelemetry),
          onOpenSafetyNumber: _openSafetyNumber,
          onSetupReconnection: () => showReconnectionSetupSheet(
            context: context,
            controller: controller,
          ),
          onDestroyRoom: _destroyRoom,
        ),
        if (_showTelemetry) _buildTelemetryPanel(context, controller),
        if (!controller.isKeyMismatch &&
            controller.isPeerVerified &&
            controller.matchedContactName == null)
          _buildVerificationPrompt(context, controller),
        Expanded(
          child: CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (_showTelemetry) {
                  setState(() => _showTelemetry = false);
                } else if (_showTrustForm) {
                  setState(() => _showTrustForm = false);
                }
              },
            },
            child: ListView.builder(
              controller: _scrollController,
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spaceLg,
                vertical: tokens.spaceMd,
              ),
              itemCount: controller.messages.length,
              itemBuilder: (context, index) {
                final msg = controller.messages[index];
                final prev = index > 0 ? controller.messages[index - 1] : null;
                final needsDateSeparator =
                    prev == null || !_isSameDay(prev.timestamp, msg.timestamp);
                final groupedWithPrevious = prev != null &&
                    !needsDateSeparator &&
                    !prev.isSystem &&
                    !msg.isSystem &&
                    prev.isMe == msg.isMe &&
                    msg.timestamp.difference(prev.timestamp).inMinutes < 3;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (needsDateSeparator) _DateSeparator(date: msg.timestamp),
                    ChatMessageBubble(
                      key: ValueKey(msg.id),
                      message: msg,
                      isSessionVerified: controller.isPeerVerified,
                      isKeyMismatch: controller.isKeyMismatch,
                      messageExpirationMinutes: room.messageExpirationMinutes,
                      isCompactContainer: widget.isEmbedded,
                      groupedWithPrevious: groupedWithPrevious,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        ChatInputBar(
          controller: _messageController,
          isConnected: room.symmetricKey != null && !controller.isKeyMismatch,
          onSend: _sendMessage,
        ),
      ],
    );

    if (widget.isEmbedded) {
      return chatColumn;
    }

    return Scaffold(
      body: SafeArea(child: chatColumn),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(tokens.spaceXl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, size: 48, color: tokens.textMuted),
            SizedBox(height: tokens.spaceMd),
            Text(
              'No active secure room',
              style: context.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryPanel(
    BuildContext context,
    RoomSessionController controller,
  ) {
    final tokens = context.tokens;
    final room = controller.activeRoom!;
    final rtt = controller.latency;
    final latencyText = rtt != null ? '$rtt ms' : 'Measuring...';
    final pathText = controller.isWebRTCOpen
        ? 'Direct peer-to-peer (WebRTC)'
        : 'Secure relay (Encrypted)';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(tokens.spaceLg),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        border: Border(
          bottom: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Wrap(
        spacing: tokens.spaceXl,
        runSpacing: tokens.spaceSm,
        children: [
          _TelemetryItem(label: 'Transport Path', value: pathText),
          _TelemetryItem(label: 'Round-Trip Latency', value: latencyText),
          _TelemetryItem(
            label: 'Local X25519',
            value: SafetyNumber.shortFingerprint(room.myX25519PublicKeyHex),
            monospace: true,
          ),
          _TelemetryItem(
            label: 'Peer X25519',
            value: room.peerX25519PublicKeyHex != null
                ? SafetyNumber.shortFingerprint(room.peerX25519PublicKeyHex!)
                : 'Negotiating...',
            monospace: true,
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationPrompt(
    BuildContext context,
    RoomSessionController controller,
  ) {
    final tokens = context.tokens;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spaceLg,
        vertical: tokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: tokens.unverifiedBg,
        border: Border(
          bottom: BorderSide(color: tokens.unverifiedBorder, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: tokens.spaceSm,
            runSpacing: tokens.spaceXs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              EnclineStatusBadge(
                label: 'Unverified Peer — Compare Safety Number',
                icon: Icons.gpp_maybe_outlined,
                tone: EnclineBadgeTone.unverified,
                onTap: _openSafetyNumber,
              ),
              if (!_showTrustForm)
                TextButton(
                  onPressed: () => setState(() => _showTrustForm = true),
                  child: const Text('Pin Contact'),
                ),
            ],
          ),
          if (_showTrustForm) ...[
            SizedBox(height: tokens.spaceSm),
            Row(
              children: [
                Expanded(
                  child: EnclineTextField(
                    controller: _nameController,
                    label: 'Contact nickname',
                    hintText: 'e.g. Alice',
                  ),
                ),
                SizedBox(width: tokens.spaceSm),
                EnclinePrimaryButton(
                  label: 'Trust',
                  onPressed: () => _saveAsTrusted(controller),
                ),
                SizedBox(width: tokens.spaceXs),
                TextButton(
                  onPressed: () => setState(() => _showTrustForm = false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DateSeparator extends StatelessWidget {
  final DateTime date;
  const _DateSeparator({required this.date});

  String _label() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.spaceMd),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.spaceSm + 4),
            child: Text(
              _label(),
              style: tokens.captionStyle(color: tokens.text3),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _TelemetryItem extends StatelessWidget {
  final String label;
  final String value;
  final bool monospace;

  const _TelemetryItem({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: context.textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: monospace
              ? tokens.monoStyle(fontSize: 12, fontWeight: FontWeight.w600)
              : context.textTheme.labelLarge,
        ),
      ],
    );
  }
}
