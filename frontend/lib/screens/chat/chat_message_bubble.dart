import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/message.dart';
import '../../theme/encline_tokens.dart';

class ChatMessageBubble extends StatefulWidget {
  final Message message;
  final bool isSessionVerified;
  final bool isKeyMismatch;
  final int messageExpirationMinutes;
  final bool isCompactContainer;
  final bool groupedWithPrevious;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isSessionVerified,
    required this.isKeyMismatch,
    required this.messageExpirationMinutes,
    this.isCompactContainer = false,
    this.groupedWithPrevious = false,
  });

  @override
  State<ChatMessageBubble> createState() => _ChatMessageBubbleState();
}

class _ChatMessageBubbleState extends State<ChatMessageBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late Animation<double> _opacityAnim;
  late Animation<Offset> _slideAnim;
  bool _hovered = false;
  bool _tappedReveal = false;
  bool _initializedAnim = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedAnim) return;
    _initializedAnim = true;

    final duration = context.motionDuration(const Duration(milliseconds: 190));
    _entryController.duration = duration;
    _opacityAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: duration == Duration.zero ? Offset.zero : const Offset(0, 4),
      end: Offset.zero,
    ).animate(_opacityAnim);

    if (duration == Duration.zero) {
      _entryController.value = 1.0;
    } else {
      _entryController.forward();
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  double? _ttlProgress() {
    if (widget.messageExpirationMinutes <= 0) return null;
    final elapsedMs =
        DateTime.now().difference(widget.message.timestamp).inMilliseconds;
    final totalMs = widget.messageExpirationMinutes * 60 * 1000;
    if (totalMs <= 0) return null;
    return (1.0 - (elapsedMs / totalMs)).clamp(0.0, 1.0);
  }

  String? _remainingMessageLabel() {
    if (widget.messageExpirationMinutes <= 0) return null;
    final elapsedSec =
        DateTime.now().difference(widget.message.timestamp).inSeconds;
    final totalSec = widget.messageExpirationMinutes * 60;
    final remaining = totalSec - elapsedSec;
    if (remaining <= 0) return '0s';
    if (remaining < 60) return '${remaining}s';
    final mins = (remaining / 60).ceil();
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    if (widget.message.isSystem) {
      return Center(
        child: Container(
          margin: EdgeInsets.symmetric(vertical: tokens.spaceSm),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            border: Border.all(color: tokens.border, width: 1),
          ),
          child: Text(
            widget.message.text,
            textAlign: TextAlign.center,
            style: tokens.captionStyle(color: tokens.text2),
          ),
        ),
      );
    }

    final isMe = widget.message.isMe;
    final bgColor = isMe ? colors.primary : tokens.surface2;
    final fgColor = isMe ? colors.onPrimary : tokens.text1;
    final metaColor =
        isMe ? colors.onPrimary.withValues(alpha: 0.85) : tokens.text2;
    final verifiedColor = isMe
        ? colors.onPrimary.withValues(alpha: 0.92)
        : (widget.isKeyMismatch ? tokens.keyMismatch : tokens.verified);

    final timeStr =
        '${widget.message.timestamp.hour.toString().padLeft(2, '0')}:${widget.message.timestamp.minute.toString().padLeft(2, '0')}';
    final ttlLabel = _remainingMessageLabel();
    final ttlProgress = _ttlProgress();
    final showTimestamp = _hovered || _tappedReveal;

    final topMargin = widget.groupedWithPrevious ? 2.0 : 8.0;

    return AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        return Opacity(
          opacity: _opacityAnim.value,
          child: Transform.translate(
            offset: _slideAnim.value,
            child: child,
          ),
        );
      },
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: () => setState(() => _tappedReveal = !_tappedReveal),
            child: Semantics(
              label:
                  '${isMe ? 'Sent' : 'Received'} message at $timeStr, ${widget.isSessionVerified && !widget.isKeyMismatch ? 'signature verified' : 'unverified'}: ${widget.message.text}',
              child: Container(
                margin: EdgeInsets.only(top: topMargin, bottom: 2),
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width *
                      (widget.isCompactContainer ? 0.54 : 0.78),
                ),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(tokens.radiusMd),
                    topRight: Radius.circular(tokens.radiusMd),
                    bottomLeft: Radius.circular(isMe ? tokens.radiusMd : 4),
                    bottomRight: Radius.circular(isMe ? 4 : tokens.radiusMd),
                  ),
                  border: isMe
                      ? null
                      : Border.all(color: tokens.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.message.text,
                      style: tokens.bodyStyle(color: fgColor).copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          widget.isSessionVerified && !widget.isKeyMismatch
                              ? Icons.lock_outline
                              : Icons.gpp_maybe_outlined,
                          size: 12,
                          color: verifiedColor,
                        ),
                        if (ttlLabel != null && ttlProgress != null) ...[
                          _DisappearingRing(
                            progress: ttlProgress,
                            color: metaColor,
                          ),
                          Text(
                            ttlLabel,
                            style: tokens.monoStyle(
                              fontSize: 10.5,
                              color: metaColor,
                            ),
                          ),
                        ],
                        AnimatedSize(
                          duration: context.motionDuration(
                            const Duration(milliseconds: 140),
                          ),
                          curve: Curves.easeOutCubic,
                          child: showTimestamp
                              ? Padding(
                                  padding: const EdgeInsets.only(left: 2),
                                  child: Text(
                                    timeStr,
                                    style: tokens.monoStyle(
                                      fontSize: 10.5,
                                      color: metaColor,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DisappearingRing extends StatelessWidget {
  final double progress;
  final Color color;

  const _DisappearingRing({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(11, 11),
      painter: _RingPainter(progress: progress, color: color),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _RingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 1;
    final track = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;

    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
