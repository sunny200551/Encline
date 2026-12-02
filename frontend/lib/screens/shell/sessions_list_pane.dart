import 'package:flutter/material.dart';
import '../../core/navigation_state.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../models/room.dart';
import '../../models/trusted_contact.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_pulse.dart';

class SessionsListPane extends StatefulWidget {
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
  State<SessionsListPane> createState() => _SessionsListPaneState();
}

class _SessionsListPaneState extends State<SessionsListPane> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final showContacts = widget.nav.activeSection == AppSection.contacts;
    final q = _query.trim().toUpperCase();

    final filteredRooms = q.isEmpty
        ? widget.recentRooms
        : widget.recentRooms
            .where((r) => r.id.toUpperCase().contains(q))
            .toList();

    final filteredContacts = q.isEmpty
        ? widget.trustedContacts
        : widget.trustedContacts.where((c) {
            return c.nickname.toUpperCase().contains(q) ||
                c.ed25519PublicKeyHex.toUpperCase().contains(q);
          }).toList();

    return Container(
      height: double.infinity,
      decoration: BoxDecoration(
        color: tokens.surface1,
        border: Border(
          right: BorderSide(color: tokens.border, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.spaceMd,
              tokens.spaceMd,
              tokens.spaceSm,
              tokens.spaceSm,
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: tokens.accentText, size: 20),
                SizedBox(width: tokens.spaceSm),
                Expanded(
                  child: Text(
                    'ENCLINE',
                    overflow: TextOverflow.ellipsis,
                    style: tokens.wordmarkStyle(fontSize: 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  tooltip: 'New room',
                  onPressed: widget.nav.openCreate,
                ),
                IconButton(
                  icon: const Icon(Icons.security_outlined, size: 20),
                  tooltip: 'Security Center',
                  onPressed: widget.nav.openSettings,
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.spaceMd),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              style: tokens.bodyStyle(color: tokens.text1),
              decoration: InputDecoration(
                hintText: showContacts ? 'Search contacts' : 'Search room ID',
                prefixIcon: Icon(
                  Icons.search,
                  size: 18,
                  color: tokens.text3,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            ),
          ),
          SizedBox(height: tokens.spaceSm),
          Container(
            padding: EdgeInsets.symmetric(horizontal: tokens.spaceMd),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: tokens.border, width: 1),
              ),
            ),
            child: Row(
              children: [
                _UnderlineTab(
                  label: 'Chats',
                  selected: !showContacts,
                  onTap: () => widget.nav.selectSection(AppSection.chats),
                ),
                SizedBox(width: tokens.spaceLg),
                _UnderlineTab(
                  label: 'Contacts',
                  selected: showContacts,
                  onTap: () => widget.nav.selectSection(AppSection.contacts),
                ),
              ],
            ),
          ),
          Expanded(
            child: widget.isLoading
                ? _buildPulseSkeleton(tokens)
                : showContacts
                    ? _ContactsList(
                        contacts: filteredContacts,
                        hasFilter: q.isNotEmpty,
                        onReconnect: widget.onReconnectContact,
                        onJoinRoom: () => widget.nav.openJoin(),
                      )
                    : _RoomsList(
                        rooms: filteredRooms,
                        hasFilter: q.isNotEmpty,
                        activeRoomId: widget.session.activeRoom?.id,
                        onOpenRoom: widget.onOpenRoom,
                        onDeleteRoom: widget.onDeleteRoom,
                        onCreateRoom: widget.nav.openCreate,
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulseSkeleton(EnclineTokens tokens) {
    return Padding(
      padding: EdgeInsets.all(tokens.spaceMd),
      child: Column(
        children: [
          const EnclinePulseBox(height: 56),
          SizedBox(height: tokens.spaceSm),
          const EnclinePulseBox(height: 56),
          SizedBox(height: tokens.spaceSm),
          const EnclinePulseBox(height: 56),
        ],
      ),
    );
  }
}

class _UnderlineTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _UnderlineTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Semantics(
      button: true,
      selected: selected,
      label: '$label tab',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? colors.primary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: tokens.titleStyle(
              color: selected ? tokens.text1 : tokens.text2,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ).copyWith(fontSize: 13.5),
          ),
        ),
      ),
    );
  }
}

class _RoomsList extends StatelessWidget {
  final List<Room> rooms;
  final bool hasFilter;
  final String? activeRoomId;
  final ValueChanged<Room> onOpenRoom;
  final ValueChanged<String> onDeleteRoom;
  final VoidCallback onCreateRoom;

  const _RoomsList({
    required this.rooms,
    required this.hasFilter,
    required this.activeRoomId,
    required this.onOpenRoom,
    required this.onDeleteRoom,
    required this.onCreateRoom,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    if (rooms.isEmpty) {
      return _SidebarEmptyState(
        icon: Icons.lock_outline,
        message: hasFilter
            ? 'No matching room IDs found.'
            : 'No active rooms right now.',
        actionLabel: hasFilter ? null : 'New room',
        onAction: hasFilter ? null : onCreateRoom,
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(tokens.spaceSm),
      itemCount: rooms.length,
      separatorBuilder: (_, _) => SizedBox(height: tokens.spaceXs),
      itemBuilder: (context, index) {
        final room = rooms[index];
        final remaining = room.remainingSeconds;
        final minutes = (remaining ~/ 60).toString().padLeft(2, '0');
        final seconds = (remaining % 60).toString().padLeft(2, '0');
        final isActive = activeRoomId == room.id;

        return Semantics(
          button: true,
          selected: isActive,
          label: 'Open room ${room.id}',
          child: InkWell(
            onTap: () => onOpenRoom(room),
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spaceSm + 4,
                vertical: tokens.spaceSm,
              ),
              decoration: BoxDecoration(
                color: isActive ? tokens.surface3 : tokens.surface1,
                borderRadius: BorderRadius.circular(tokens.radiusSm),
                border: Border.all(
                  color: isActive ? tokens.borderStrong : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  IdenticonWidget(
                    publicKeyHex: room.peerEd25519PublicKeyHex ??
                        room.myEd25519PublicKeyHex,
                    size: 36,
                  ),
                  SizedBox(width: tokens.spaceSm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.id,
                          style: tokens.monoStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Expires $minutes:$seconds',
                          style: tokens.captionStyle(color: tokens.text2),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: colors.error, size: 18),
                    tooltip: 'Shred room ${room.id}',
                    onPressed: () => onDeleteRoom(room.id),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ContactsList extends StatelessWidget {
  final List<TrustedContact> contacts;
  final bool hasFilter;
  final ValueChanged<TrustedContact> onReconnect;
  final VoidCallback onJoinRoom;

  const _ContactsList({
    required this.contacts,
    required this.hasFilter,
    required this.onReconnect,
    required this.onJoinRoom,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    if (contacts.isEmpty) {
      return _SidebarEmptyState(
        icon: Icons.people_outline,
        message: hasFilter
            ? 'No matching contacts found.'
            : 'Verified peers appear here after pairing.',
        actionLabel: hasFilter ? null : 'Join room',
        onAction: hasFilter ? null : onJoinRoom,
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(tokens.spaceSm),
      itemCount: contacts.length,
      separatorBuilder: (_, _) => SizedBox(height: tokens.spaceXs),
      itemBuilder: (context, index) {
        final contact = contacts[index];
        return Semantics(
          button: true,
          label: 'Reconnect to ${contact.nickname}',
          child: InkWell(
            onTap: () => onReconnect(contact),
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spaceSm + 4,
                vertical: tokens.spaceSm,
              ),
              decoration: BoxDecoration(
                color: tokens.surface1,
                borderRadius: BorderRadius.circular(tokens.radiusSm),
              ),
              child: Row(
                children: [
                  IdenticonWidget(
                    publicKeyHex: contact.ed25519PublicKeyHex,
                    size: 36,
                  ),
                  SizedBox(width: tokens.spaceSm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contact.nickname,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.titleStyle().copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          SafetyNumber.shortFingerprint(
                            contact.ed25519PublicKeyHex,
                          ),
                          style: tokens.monoStyle(
                            fontSize: 11.5,
                            color: tokens.text2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: tokens.text3, size: 18),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SidebarEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SidebarEmptyState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(tokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: tokens.text3),
            SizedBox(height: tokens.spaceSm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: tokens.bodyStyle(color: tokens.text2),
            ),
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: tokens.spaceMd),
              EnclineSecondaryButton(
                label: actionLabel!,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
