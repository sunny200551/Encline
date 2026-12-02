import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';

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
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(tokens.spaceXxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: EnclineCard(
            padding: EdgeInsets.all(tokens.spaceXl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: tokens.surfaceSubtle,
                    borderRadius: BorderRadius.circular(tokens.radiusLg),
                    border: Border.all(color: tokens.borderSubtle, width: 1),
                  ),
                  child: Icon(
                    Icons.verified_user_outlined,
                    size: 32,
                    color: colors.primary,
                  ),
                ),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'Encline Private Workspace',
                  textAlign: TextAlign.center,
                  style: context.textTheme.headlineMedium,
                ),
                SizedBox(height: tokens.spaceSm),
                Text(
                  'Create a temporary room or enter a room ID to establish an X25519 + ChaCha20-Poly1305 encrypted session.',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium,
                ),
                SizedBox(height: tokens.spaceXl),
                Wrap(
                  spacing: tokens.spaceMd,
                  runSpacing: tokens.spaceSm,
                  alignment: WrapAlignment.center,
                  children: [
                    EnclinePrimaryButton(
                      label: 'Create Room',
                      icon: Icons.add,
                      onPressed: onCreateRoom,
                    ),
                    EnclineSecondaryButton(
                      label: 'Join Room',
                      icon: Icons.qr_code_scanner,
                      onPressed: onJoinRoom,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
