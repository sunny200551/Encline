import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';

class WorkspaceWelcomeView extends StatelessWidget {
  final VoidCallback onCreateRoom;
  final VoidCallback onJoinRoom;

  const WorkspaceWelcomeView({
    super.key,
    required this.onCreateRoom,
    required this.onJoinRoom,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(tokens.spaceXl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: tokens.surface1,
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  border: Border.all(color: tokens.border, width: 1),
                ),
                child: Icon(
                  Icons.lock_outline,
                  size: 26,
                  color: tokens.accentText,
                ),
              ),
              SizedBox(height: tokens.spaceLg),
              Text(
                'Encline Private Workspace',
                textAlign: TextAlign.center,
                style: tokens.displayStyle().copyWith(fontSize: 22),
              ),
              SizedBox(height: tokens.spaceSm),
              Text(
                'Start an ephemeral room or join a peer with an invite code.',
                textAlign: TextAlign.center,
                style: tokens.bodyStyle(color: tokens.text2),
              ),
              SizedBox(height: tokens.spaceLg),
              Wrap(
                spacing: tokens.spaceSm + 4,
                runSpacing: tokens.spaceSm,
                alignment: WrapAlignment.center,
                children: [
                  EnclinePrimaryButton(
                    label: 'New room',
                    icon: Icons.add,
                    onPressed: onCreateRoom,
                  ),
                  EnclineSecondaryButton(
                    label: 'Join',
                    icon: Icons.qr_code_scanner,
                    onPressed: onJoinRoom,
                  ),
                ],
              ),
              SizedBox(height: tokens.spaceXl),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 560;
                  final cards = [
                    const _FeatureTile(
                      step: '01',
                      icon: Icons.vpn_key_outlined,
                      title: 'Room Code Only',
                      subtitle:
                          'Share a 6-character code or QR with zero accounts or phone numbers.',
                    ),
                    const _FeatureTile(
                      step: '02',
                      icon: Icons.verified_user_outlined,
                      title: 'Safety Numbers',
                      subtitle:
                          'Compare visual fingerprints or scan QR in chat to confirm peer identity.',
                    ),
                    const _FeatureTile(
                      step: '03',
                      icon: Icons.timer_outlined,
                      title: 'Auto-Shred',
                      subtitle:
                          'Set disappearing message timers and shred local history on exit.',
                    ),
                  ];

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: cards[0]),
                        SizedBox(width: tokens.spaceMd),
                        Expanded(child: cards[1]),
                        SizedBox(width: tokens.spaceMd),
                        Expanded(child: cards[2]),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      cards[0],
                      SizedBox(height: tokens.spaceSm),
                      cards[1],
                      SizedBox(height: tokens.spaceSm),
                      cards[2],
                    ],
                  );
                },
              ),
              SizedBox(height: tokens.spaceLg),
              Wrap(
                spacing: tokens.spaceMd,
                runSpacing: tokens.spaceSm,
                alignment: WrapAlignment.center,
                children: const [
                  _ShortcutBadge(keys: 'Ctrl+K', label: 'New room'),
                  _ShortcutBadge(keys: 'Esc', label: 'Toggle inspector'),
                  _ShortcutBadge(keys: 'Enter', label: 'Send message'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final String step;
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureTile({
    required this.step,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: EdgeInsets.all(tokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.surface1,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: tokens.accentText),
              const Spacer(),
              Text(
                step,
                style: tokens.monoStyle(fontSize: 11, color: tokens.text3),
              ),
            ],
          ),
          SizedBox(height: tokens.spaceSm + 4),
          Text(
            title,
            style: tokens.titleStyle().copyWith(fontSize: 14),
          ),
          SizedBox(height: tokens.spaceXs),
          Text(
            subtitle,
            style: tokens.captionStyle(color: tokens.text2),
          ),
        ],
      ),
    );
  }
}

class _ShortcutBadge extends StatelessWidget {
  final String keys;
  final String label;

  const _ShortcutBadge({required this.keys, required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: tokens.borderStrong, width: 1),
          ),
          child: Text(
            keys,
            style: tokens.monoStyle(fontSize: 11, color: tokens.text1),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: tokens.captionStyle(color: tokens.text2)),
      ],
    );
  }
}
