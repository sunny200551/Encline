import 'package:flutter/material.dart';
import '../../core/navigation_state.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../models/room.dart';
import '../../models/trusted_contact.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';

class SessionsListPane extends StatelessWidget {
  final AppNavigationState nav;
  final RoomSessionController session;
  final List<Room> recentRooms;
  final List<TrustedContact> trustedContacts;
  final bool isLoading;
  final ValueChanged<Room> onOpenRoom;
  final ValueChanged<String> onDeleteRoom;
  final ValueChanged<TrustedContact> onReconnectContact;

  const SessionsListPane({
    super.key,
    required this.nav,
    required this.session,
    required this.recentRooms,
    required this.trustedContacts,
    required this.isLoading,
    required this.onOpenRoom,
    required this.onDeleteRoom,
    required this.onReconnectContact,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;
    final showContacts = nav.activeSection == AppSection.contacts;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          right: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.spaceLg,
              tokens.spaceLg,
              tokens.spaceSm,
              tokens.spaceMd,
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: colors.primary, size: 22),
                SizedBox(width: tokens.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ENCLINE',
                        style: context.textTheme.titleLarge?.copyWith(
                          letterSpacing: 1.8,
                        ),
                      ),
                      Text(
                        'Ephemeral E2EE',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.security_outlined),
                  tooltip: 'Security Center',
                  onPressed: nav.openSettings,
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.spaceLg),
            child: Row(
              children: [
                Expanded(
                  child: EnclinePrimaryButton(
                    label: 'Create',
                    icon: Icons.add,
                    onPressed: nav.openCreate,
                  ),
                ),
                SizedBox(width: tokens.spaceSm),
                Expanded(
                  child: EnclineSecondaryButton(
                    label: 'Join',
                    icon: Icons.qr_code_scanner,
                    onPressed: () => nav.openJoin(),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.spaceLg),
            child: Wrap(
              spacing: tokens.spaceSm,
              runSpacing: tokens.spaceXs,
              children: [
                EnclineChoiceChip(
                  label: 'Chats',
                  selected: !showContacts,
                  onSelected: () => nav.selectSection(AppSection.chats),
                ),
                EnclineChoiceChip(
                  label: 'Contacts',
                  selected: showContacts,
                  onSelected: () => nav.selectSection(AppSection.contacts),
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          const Divider(),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : showContacts
                    ? _ContactsList(
                        contacts: trustedContacts,
                        onReconnect: onReconnectContact,
                      )
                    : _RoomsList(
                        rooms: recentRooms,
                        activeRoomId: session.activeRoom?.id,
                        onOpenRoom: onOpenRoom,
                        onDeleteRoom: onDeleteRoom,
                      ),
          ),
        ],
      ),
    );
  }
}

class _RoomsList extends StatelessWidget {
  final List<Room> rooms;
  final String? activeRoomId;
  final ValueChanged<Room> onOpenRoom;
  final ValueChanged<String> onDeleteRoom;

  const _RoomsList({
    required this.rooms,
    required this.activeRoomId,
    required this.onOpenRoom,
    required this.onDeleteRoom,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    if (rooms.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(tokens.spaceXl),
          child: Text(
            'No active sessions.\nCreate or join a room to begin.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(tokens.spaceMd),
      itemCount: rooms.length,
      separatorBuilder: (_, _) => SizedBox(height: tokens.spaceSm),
      itemBuilder: (context, index) {
        final room = rooms[index];
        final remaining = room.remainingSeconds;
        final minutes = remaining ~/ 60;
        final seconds = remaining % 60;
        final isActive = activeRoomId == room.id;

        return EnclineCard(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spaceMd,
            vertical: tokens.spaceSm,
          ),
          backgroundColor: isActive ? tokens.surfaceElevated : colors.surface,
          borderColor: isActive ? colors.primary : tokens.borderSubtle,
          onTap: () => onOpenRoom(room),
          semanticLabel: 'Open room ${room.id}',
          child: Row(
            children: [
              IdenticonWidget(
                publicKeyHex:
                    room.peerEd25519PublicKeyHex ?? room.myEd25519PublicKeyHex,
                size: 36,
              ),
              SizedBox(width: tokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.id,
                      style: tokens.monoStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Expires ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.delete_outline, color: colors.error, size: 20),
                tooltip: 'Shred room ${room.id}',
                onPressed: () => onDeleteRoom(room.id),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ContactsList extends StatelessWidget {
  final List<TrustedContact> contacts;
  final ValueChanged<TrustedContact> onReconnect;

  const _ContactsList({
    required this.contacts,
    required this.onReconnect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    if (contacts.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(tokens.spaceXl),
          child: Text(
            'No trusted contacts pinned yet.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(tokens.spaceMd),
      itemCount: contacts.length,
      separatorBuilder: (_, _) => SizedBox(height: tokens.spaceSm),
      itemBuilder: (context, index) {
        final contact = contacts[index];
        return EnclineCard(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spaceMd,
            vertical: tokens.spaceSm,
          ),
          onTap: () => onReconnect(contact),
          semanticLabel: 'Reconnect to ${contact.nickname}',
          child: Row(
            children: [
              IdenticonWidget(
                publicKeyHex: contact.ed25519PublicKeyHex,
                size: 36,
              ),
              SizedBox(width: tokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.nickname,
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      SafetyNumber.shortFingerprint(
                        contact.ed25519PublicKeyHex,
                      ),
                      style: tokens.monoStyle(
                        fontSize: 11,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.link, color: colors.primary, size: 20),
            ],
          ),
        );
      },
    );
  }
}
