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
          constraints: const BoxConstraints(maxWidth: 440),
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
            ],
          ),
        ),
      ),
    );
  }
}
