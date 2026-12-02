import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/app_logger.dart';
import '../../core/navigation_state.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../core/update_service.dart';
import '../../core/web_update_listener.dart';
import '../../models/room.dart';
import '../../models/trusted_contact.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';
import '../../widgets/ui/encline_input.dart';
import '../../widgets/ui/encline_pulse.dart';
import '../chat/chat_screen.dart';
import '../chat/reconnection_setup_sheet.dart';
import '../chat/safety_number_screen.dart';
import '../rooms/create_room_screen.dart';
import '../rooms/join_room_screen.dart';
import '../security/security_center_screen.dart';
import 'inspector_pane.dart';
import 'sessions_list_pane.dart';
import 'workspace_welcome_view.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  List<Room> _recentRooms = [];
  List<TrustedContact> _trustedContacts = [];
  bool _isLoading = true;
  StreamSubscription<void>? _webUpdateSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalState();
    _webUpdateSub = WebUpdateListener.watchForUpdate().listen((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(days: 1),
          content: const Text('Update available'),
          action: SnackBarAction(
            label: 'Reload',
            onPressed: WebUpdateListener.activateWaitingAndReload,
          ),
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForDeepLink();
      if (mounted) {
        unawaited(UpdateService.checkForUpdates(context));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(UpdateService.checkForUpdates(context));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _webUpdateSub?.cancel();
    super.dispose();
  }

  void _checkForDeepLink() {
    try {
      final uri = Uri.base;
      final roomId = AppNavigationState.extractRoomId(uri.toString());
      if (roomId == null) return;

      AppLogger.debug('Deep link detected on startup');
      final nav = context.read<AppNavigationState>();
      nav.openJoin(initialCodeOrLink: roomId);
    } catch (e) {
      AppLogger.warn('Failed to parse startup deep link');
    }
  }

  Future<void> _loadLocalState() async {
    final storage = context.read<RoomSessionController>().storage;
    final rooms = await storage.getRecentRooms();
    final contacts = await storage.getTrustedContacts();
    if (!mounted) return;
    setState(() {
      _recentRooms = rooms;
      _trustedContacts = contacts;
      _isLoading = false;
    });
  }

  Future<void> _deleteRoom(String roomId) async {
    final storage = context.read<RoomSessionController>().storage;
    await storage.deleteRoomData(roomId);
    await _loadLocalState();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Room data shredded.')),
    );
  }

  Future<void> _openRecentRoom(Room room, {required bool isCompact}) async {
    final session = context.read<RoomSessionController>();
    final nav = context.read<AppNavigationState>();
    await session.loadRecentRoomMessages(room);
    if (!mounted) return;

    if (isCompact) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ChatScreen()),
      );
      await _loadLocalState();
    } else {
      nav.openChat(room.id);
    }
  }

  Future<void> _reconnectToContact(
    TrustedContact contact, {
    required bool isCompact,
  }) async {
    final session = context.read<RoomSessionController>();
    session.expectedEd25519Key = contact.ed25519PublicKeyHex;

    final hasPasscode = contact.reconnectPasscode != null &&
        contact.reconnectPasscode!.isNotEmpty;

    if (hasPasscode) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Reconnect to ${contact.nickname}'),
          content: Text(
            'A locked reconnection passcode is saved for ${contact.nickname}. Use Quick Reconnect or enter a new Room ID.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _showRoomIdReconnectDialog(contact, isCompact: isCompact);
              },
              child: const Text('Use Room ID'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await _performPasscodeReconnection(
                  contact,
                  contact.reconnectPasscode!,
                  isCompact: isCompact,
                );
              },
              child: const Text('Quick Reconnect'),
            ),
          ],
        ),
      );
    } else {
      await _showRoomIdReconnectDialog(contact, isCompact: isCompact);
    }
  }

  Future<void> _showRoomIdReconnectDialog(
    TrustedContact contact, {
    required bool isCompact,
  }) async {
    final idController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reconnect: ${contact.nickname}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the Room ID shared by ${contact.nickname}. Your client will verify their pinned Ed25519 key.',
              style: ctx.textTheme.bodyMedium,
            ),
            SizedBox(height: ctx.tokens.spaceMd),
            EnclineTextField(
              controller: idController,
              label: 'Room ID',
              hintText: 'ABC123',
              monospace: true,
              maxLength: 10,
              autofocus: true,
              prefixIcon: Icons.vpn_key_outlined,
              textCapitalization: TextCapitalization.characters,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final roomId = idController.text.trim().toUpperCase();
              if (roomId.length < 6) return;
              Navigator.of(ctx).pop();
              await _performRoomIdReconnection(
                contact,
                roomId,
                isCompact: isCompact,
              );
            },
            child: const Text('Connect & Verify'),
          ),
        ],
      ),
    );
    idController.dispose();
  }

  Future<void> _performRoomIdReconnection(
    TrustedContact contact,
    String roomId, {
    required bool isCompact,
  }) async {
    final session = context.read<RoomSessionController>();
    final nav = context.read<AppNavigationState>();

    if (!isCompact) {
      nav.openChat(roomId);
      await session.joinRoom(
        roomId: roomId,
        expectedEd25519PublicKeyHex: contact.ed25519PublicKeyHex,
      );
      if (mounted && session.status == SessionStatus.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(session.errorMessage ?? 'Reconnect failed.')),
        );
        nav.openWelcome();
      }
      return;
    }

    await _runCompactConnectionFlow(
      () => session.joinRoom(
        roomId: roomId,
        expectedEd25519PublicKeyHex: contact.ed25519PublicKeyHex,
      ),
    );
  }

  Future<void> _performPasscodeReconnection(
    TrustedContact contact,
    String passcode, {
    required bool isCompact,
  }) async {
    final session = context.read<RoomSessionController>();
    final nav = context.read<AppNavigationState>();

    if (!isCompact) {
      nav.openChat(passcode);
      await session.reconnectWithPasscode(
        passcode: passcode,
        expectedEd25519PublicKeyHex: contact.ed25519PublicKeyHex,
      );
      if (mounted && session.status == SessionStatus.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(session.errorMessage ?? 'Reconnect failed.')),
        );
        nav.openWelcome();
      }
      return;
    }

    await _runCompactConnectionFlow(
      () => session.reconnectWithPasscode(
        passcode: passcode,
        expectedEd25519PublicKeyHex: contact.ed25519PublicKeyHex,
      ),
    );
  }

  Future<void> _runCompactConnectionFlow(Future<void> Function() task) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    await task();
    if (!mounted) return;
    Navigator.of(context).pop();

    final session = context.read<RoomSessionController>();
    if (session.activeRoom != null && session.status != SessionStatus.error) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ChatScreen()),
      );
      await _loadLocalState();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(session.errorMessage ?? 'Failed to connect.'),
        ),
      );
    }
  }

  Widget _buildWideWorkspace(
    AppNavigationState nav,
    RoomSessionController session,
  ) {
    final dest = nav.destination;
    if (dest is CreateRoomDestination) {
      return CreateRoomScreen(
        isEmbedded: true,
        onEnterChat: () {
          _loadLocalState();
          if (session.activeRoom != null) {
            nav.openChat(session.activeRoom!.id);
          }
        },
        onCancel: () {
          _loadLocalState();
          nav.openWelcome();
        },
      );
    }
    if (dest is JoinRoomDestination) {
      return JoinRoomScreen(
        isEmbedded: true,
        initialCodeOrLink: dest.initialCodeOrLink,
        onJoined: () {
          _loadLocalState();
          if (session.activeRoom != null) {
            nav.openChat(session.activeRoom!.id);
          }
        },
        onCancel: () {
          _loadLocalState();
          nav.openWelcome();
        },
      );
    }
    if (dest is SafetyNumberDestination) {
      return SafetyNumberScreen(
        isEmbedded: true,
        onBack: () {
          if (session.activeRoom != null) {
            nav.openChat(session.activeRoom!.id);
          } else {
            nav.openWelcome();
          }
        },
      );
    }
    if (dest is SettingsDestination) {
      return SecurityCenterScreen(
        isEmbedded: true,
        onBack: () {
          _loadLocalState();
          nav.openWelcome();
        },
        onReconnectContact: (c) =>
            _reconnectToContact(c, isCompact: false),
      );
    }
    if (dest is ChatDestination) {
      if (session.activeRoom == null) {
        return WorkspaceWelcomeView(
          onCreateRoom: nav.openCreate,
          onJoinRoom: () => nav.openJoin(),
        );
      }
      return ChatScreen(
        isEmbedded: true,
        onOpenSafetyNumber: nav.openSafetyNumber,
      );
    }

    return WorkspaceWelcomeView(
      onCreateRoom: nav.openCreate,
      onJoinRoom: () => nav.openJoin(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<AppNavigationState>();
    final session = context.watch<RoomSessionController>();
    final tokens = context.tokens;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            nav.openCreate,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            nav.openCreate,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (nav.destination is SafetyNumberDestination &&
              session.activeRoom != null) {
            nav.openChat(session.activeRoom!.id);
          } else if (nav.destination is SettingsDestination ||
              nav.destination is CreateRoomDestination ||
              nav.destination is JoinRoomDestination) {
            nav.openWelcome();
          } else if (!nav.inspectorCollapsed) {
            nav.setInspectorCollapsed(true);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isThreePane = width >= 1280;
            final isTwoPane = width >= 720 && width < 1280;

            // Auto-route wide viewports into Chat when handshake completes
            if ((isThreePane || isTwoPane) &&
                session.activeRoom != null &&
                session.status == SessionStatus.handshakeComplete &&
                nav.destination is! ChatDestination &&
                nav.destination is! SafetyNumberDestination &&
                nav.destination is! CreateRoomDestination) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && session.activeRoom != null) {
                  nav.openChat(session.activeRoom!.id);
                }
              });
            }

            if (isThreePane || isTwoPane) {
              final showInspector = isThreePane && !nav.inspectorCollapsed;
              return Scaffold(
                body: SafeArea(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: isThreePane ? 300 : 296,
                        child: SessionsListPane(
                          nav: nav,
                          session: session,
                          recentRooms: _recentRooms,
                          trustedContacts: _trustedContacts,
                          isLoading: _isLoading,
                          onOpenRoom: (r) =>
                              _openRecentRoom(r, isCompact: false),
                          onDeleteRoom: _deleteRoom,
                          onReconnectContact: (c) =>
                              _reconnectToContact(c, isCompact: false),
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: _buildWideWorkspace(nav, session),
                            ),
                            if (isThreePane && nav.inspectorCollapsed)
                              Positioned(
                                top: tokens.spaceSm,
                                right: tokens.spaceSm,
                                child: Tooltip(
                                  message: 'Show Session Inspector',
                                  child: IconButton(
                                    onPressed: () =>
                                        nav.setInspectorCollapsed(false),
                                    icon: const Icon(
                                      Icons.vertical_split_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (showInspector)
                        SizedBox(
                          width: 312,
                          child: InspectorPane(
                            session: session,
                            onCompareSafetyNumber: nav.openSafetyNumber,
                            onSetupReconnection: () {
                              if (session.activeRoom == null) return;
                              showReconnectionSetupSheet(
                                context: context,
                                controller: session,
                              );
                            },
                            onCollapse: () => nav.setInspectorCollapsed(true),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }

            // Mobile stacked layout (< 720px) with bottom navigation
            return Scaffold(
              body: SafeArea(
                child: _buildCompactBody(nav, session),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: nav.activeSection.index,
                onDestinationSelected: (idx) {
                  nav.selectSection(AppSection.values[idx]);
                  _loadLocalState();
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline),
                    selectedIcon: Icon(Icons.chat_bubble),
                    label: 'Chats',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people),
                    label: 'Contacts',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.add_circle_outline),
                    selectedIcon: Icon(Icons.add_circle),
                    label: 'New',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.security_outlined),
                    selectedIcon: Icon(Icons.security),
                    label: 'Settings',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCompactBody(
    AppNavigationState nav,
    RoomSessionController session,
  ) {
    switch (nav.activeSection) {
      case AppSection.chats:
        return _CompactChatsTab(
          recentRooms: _recentRooms,
          isLoading: _isLoading,
          activeRoomId: session.activeRoom?.id,
          identityPublicKeyHex: session.myIdentityPublicKeyHex ?? '',
          onCreate: () => nav.setNewRoomMode(isJoin: false),
          onJoin: () => nav.setNewRoomMode(isJoin: true),
          onOpenRoom: (r) => _openRecentRoom(r, isCompact: true),
          onDeleteRoom: _deleteRoom,
        );
      case AppSection.contacts:
        return _CompactContactsTab(
          contacts: _trustedContacts,
          isLoading: _isLoading,
          onReconnect: (c) => _reconnectToContact(c, isCompact: true),
        );
      case AppSection.newRoom:
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.tokens.spaceLg,
                context.tokens.spaceMd,
                context.tokens.spaceLg,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: EnclineChoiceChip(
                      label: 'Create Room',
                      icon: Icons.add,
                      selected: !nav.newRoomIsJoin,
                      onSelected: () => nav.setNewRoomMode(isJoin: false),
                    ),
                  ),
                  SizedBox(width: context.tokens.spaceSm),
                  Expanded(
                    child: EnclineChoiceChip(
                      label: 'Join Room',
                      icon: Icons.qr_code_scanner,
                      selected: nav.newRoomIsJoin,
                      onSelected: () => nav.setNewRoomMode(isJoin: true),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: nav.newRoomIsJoin
                  ? JoinRoomScreen(
                      isEmbedded: true,
                      initialCodeOrLink: nav.destination is JoinRoomDestination
                          ? (nav.destination as JoinRoomDestination)
                              .initialCodeOrLink
                          : null,
                      onJoined: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ChatScreen(),
                          ),
                        );
                        await _loadLocalState();
                      },
                    )
                  : CreateRoomScreen(
                      isEmbedded: true,
                      onEnterChat: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ChatScreen(),
                          ),
                        );
                        await _loadLocalState();
                      },
                    ),
            ),
          ],
        );
      case AppSection.settings:
        return SecurityCenterScreen(
          isEmbedded: true,
          onReconnectContact: (c) =>
              _reconnectToContact(c, isCompact: true),
        );
    }
  }
}

class _CompactChatsTab extends StatelessWidget {
  final List<Room> recentRooms;
  final bool isLoading;
  final String? activeRoomId;
  final String identityPublicKeyHex;
  final VoidCallback onCreate;
  final VoidCallback onJoin;
  final ValueChanged<Room> onOpenRoom;
  final ValueChanged<String> onDeleteRoom;

  const _CompactChatsTab({
    required this.recentRooms,
    required this.isLoading,
    required this.activeRoomId,
    required this.identityPublicKeyHex,
    required this.onCreate,
    required this.onJoin,
    required this.onOpenRoom,
    required this.onDeleteRoom,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Padding(
      padding: EdgeInsets.all(tokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: tokens.accentText, size: 22),
              SizedBox(width: tokens.spaceSm),
              Expanded(
                child: Text(
                  'ENCLINE',
                  overflow: TextOverflow.ellipsis,
                  style: tokens.wordmarkStyle(fontSize: 16).copyWith(
                    letterSpacing: 2.4,
                  ),
                ),
              ),
              SizedBox(width: tokens.spaceSm),
              const EnclineStatusBadge(
                label: 'E2EE Ready',
                icon: Icons.lock_outline,
                tone: EnclineBadgeTone.verified,
              ),
            ],
          ),
          SizedBox(height: tokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: EnclinePrimaryButton(
                  label: 'New room',
                  icon: Icons.add,
                  onPressed: onCreate,
                ),
              ),
              SizedBox(width: tokens.spaceSm + 4),
              Expanded(
                child: EnclineSecondaryButton(
                  label: 'Join',
                  icon: Icons.qr_code_scanner,
                  onPressed: onJoin,
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spaceMd),
          if (identityPublicKeyHex.isNotEmpty) ...[
            EnclineCard(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.spaceMd,
                vertical: tokens.spaceSm + 2,
              ),
              child: Row(
                children: [
                  IdenticonWidget(publicKeyHex: identityPublicKeyHex, size: 32),
                  SizedBox(width: tokens.spaceSm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Device Identity', style: tokens.captionStyle()),
                        Text(
                          SafetyNumber.shortFingerprint(identityPublicKeyHex),
                          style: tokens.monoStyle(
                            fontSize: 12,
                            color: tokens.text1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    tooltip: 'Copy fingerprint',
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: identityPublicKeyHex),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Identity fingerprint copied.'),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: tokens.spaceLg),
          ] else
            SizedBox(height: tokens.spaceLg),
          Text('Recent Sessions', style: context.textTheme.titleMedium),
          SizedBox(height: tokens.spaceSm),
          Expanded(
            child: isLoading
                ? Column(
                    children: [
                      const EnclinePulseBox(height: 60),
                      SizedBox(height: tokens.spaceSm),
                      const EnclinePulseBox(height: 60),
                    ],
                  )
                : recentRooms.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline, size: 28, color: tokens.text3),
                            SizedBox(height: tokens.spaceSm),
                            Text(
                              'No active rooms right now.',
                              textAlign: TextAlign.center,
                              style: context.textTheme.bodyMedium,
                            ),
                            SizedBox(height: tokens.spaceXs),
                            Text(
                              'Create a room or scan a peer QR code to begin.',
                              textAlign: TextAlign.center,
                              style: tokens.captionStyle(color: tokens.text3),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: recentRooms.length,
                        separatorBuilder: (_, _) =>
                            SizedBox(height: tokens.spaceSm),
                        itemBuilder: (context, index) {
                          final room = recentRooms[index];
                          final remaining = room.remainingSeconds;
                          final m = (remaining ~/ 60).toString().padLeft(2, '0');
                          final s = (remaining % 60).toString().padLeft(2, '0');
                          final isActive = activeRoomId == room.id;

                          return EnclineCard(
                            backgroundColor: isActive
                                ? tokens.surfaceElevated
                                : colors.surface,
                            borderColor:
                                isActive ? colors.primary : tokens.borderSubtle,
                            onTap: () => onOpenRoom(room),
                            child: Row(
                              children: [
                                IdenticonWidget(
                                  publicKeyHex: room.peerEd25519PublicKeyHex ??
                                      room.myEd25519PublicKeyHex,
                                  size: 40,
                                ),
                                SizedBox(width: tokens.spaceMd),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        room.id,
                                        style: tokens.monoStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Expires in $m:$s',
                                        style: context.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline,
                                      color: colors.error),
                                  tooltip: 'Shred room ${room.id}',
                                  onPressed: () => onDeleteRoom(room.id),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _CompactContactsTab extends StatelessWidget {
  final List<TrustedContact> contacts;
  final bool isLoading;
  final ValueChanged<TrustedContact> onReconnect;

  const _CompactContactsTab({
    required this.contacts,
    required this.isLoading,
    required this.onReconnect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Padding(
      padding: EdgeInsets.all(tokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Verified Contacts', style: context.textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(
            'Contacts pinned via Ed25519 key verification.',
            style: context.textTheme.bodyMedium,
          ),
          SizedBox(height: tokens.spaceLg),
          Expanded(
            child: isLoading
                ? Column(
                    children: [
                      const EnclinePulseBox(height: 60),
                      SizedBox(height: tokens.spaceSm),
                      const EnclinePulseBox(height: 60),
                    ],
                  )
                : contacts.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.people_outline, size: 28, color: tokens.text3),
                            SizedBox(height: tokens.spaceSm),
                            Text(
                              'No trusted contacts yet.\nVerify a peer\'s safety number in chat to pin them.',
                              textAlign: TextAlign.center,
                              style: context.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: contacts.length,
                        separatorBuilder: (_, _) =>
                            SizedBox(height: tokens.spaceSm),
                        itemBuilder: (context, index) {
                          final contact = contacts[index];
                          return EnclineCard(
                            onTap: () => onReconnect(contact),
                            child: Row(
                              children: [
                                IdenticonWidget(
                                  publicKeyHex: contact.ed25519PublicKeyHex,
                                  size: 42,
                                ),
                                SizedBox(width: tokens.spaceMd),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        contact.nickname,
                                        style: context.textTheme.titleMedium,
                                      ),
                                      Text(
                                        SafetyNumber.shortFingerprint(
                                          contact.ed25519PublicKeyHex,
                                        ),
                                        style: tokens.monoStyle(
                                          fontSize: 11.5,
                                          color: tokens.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.link, color: colors.primary),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
