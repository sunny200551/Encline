import 'package:flutter/material.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_sheet.dart';

Future<void> showKeyMismatchBlockingSheet({
  required BuildContext context,
  required VoidCallback onDestroySession,
  required VoidCallback onInspectSafetyNumber,
}) {
  return showEnclineModalSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (sheetCtx) {
      final tokens = sheetCtx.tokens;
      return PopScope(
        canPop: false,
        child: EnclineSheetScaffold(
          title: 'Identity Key Mismatch',
          trailing: Icon(
            Icons.warning_amber_rounded,
            color: tokens.keyMismatch,
            size: 28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EnclineCard(
                backgroundColor: tokens.keyMismatchBg,
                borderColor: tokens.keyMismatchBorder,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Possible interception detected',
                      style: sheetCtx.textTheme.titleMedium?.copyWith(
                        color: tokens.keyMismatch,
                      ),
                    ),
                    SizedBox(height: tokens.spaceSm),
                    Text(
                      'The peer\'s Ed25519 identity key does not match the pinned key expected for this contact or failed signature verification. Do not send sensitive messages until you verify safety numbers out-of-band.',
                      style: sheetCtx.textTheme.bodyMedium?.copyWith(
                        color: tokens.keyMismatch,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: tokens.spaceLg),
              EnclineDangerButton(
                label: 'Destroy & Exit Room',
                icon: Icons.delete_forever_outlined,
                filled: true,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  onDestroySession();
                },
              ),
              SizedBox(height: tokens.spaceSm),
              EnclineSecondaryButton(
                label: 'Inspect Safety Numbers',
                icon: Icons.qr_code_2_outlined,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  onInspectSafetyNumber();
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
