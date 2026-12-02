import 'package:flutter/foundation.dart';

enum AppSection { chats, contacts, newRoom, settings }

sealed class WorkspaceDestination {
  const WorkspaceDestination();
}

class WelcomeDestination extends WorkspaceDestination {
  const WelcomeDestination();
}

class CreateRoomDestination extends WorkspaceDestination {
  const CreateRoomDestination();
}

class JoinRoomDestination extends WorkspaceDestination {
  final String? initialCodeOrLink;
  const JoinRoomDestination({this.initialCodeOrLink});
}

class ChatDestination extends WorkspaceDestination {
  final String roomId;
  const ChatDestination({required this.roomId});
}

class SafetyNumberDestination extends WorkspaceDestination {
  const SafetyNumberDestination();
}

class SettingsDestination extends WorkspaceDestination {
  const SettingsDestination();
}

class AppNavigationState extends ChangeNotifier {
  AppSection _activeSection = AppSection.chats;
  WorkspaceDestination _destination = const WelcomeDestination();
  bool _newRoomIsJoin = false;
  bool _inspectorCollapsed = false;

  AppSection get activeSection => _activeSection;
  WorkspaceDestination get destination => _destination;
  bool get newRoomIsJoin => _newRoomIsJoin;
  bool get inspectorCollapsed => _inspectorCollapsed;

  void toggleInspector() {
    _inspectorCollapsed = !_inspectorCollapsed;
    notifyListeners();
  }

  void setInspectorCollapsed(bool collapsed) {
    if (_inspectorCollapsed == collapsed) return;
    _inspectorCollapsed = collapsed;
    notifyListeners();
  }

  void selectSection(AppSection section) {
    _activeSection = section;
    switch (section) {
      case AppSection.chats:
        if (_destination is SettingsDestination ||
            _destination is CreateRoomDestination ||
            _destination is JoinRoomDestination) {
          _destination = const WelcomeDestination();
        }
      case AppSection.contacts:
        if (_destination is SettingsDestination ||
            _destination is CreateRoomDestination ||
            _destination is JoinRoomDestination) {
          _destination = const WelcomeDestination();
        }
      case AppSection.newRoom:
        _destination = _newRoomIsJoin
            ? const JoinRoomDestination()
            : const CreateRoomDestination();
      case AppSection.settings:
        _destination = const SettingsDestination();
    }
    notifyListeners();
  }

  void setNewRoomMode({required bool isJoin, String? initialCodeOrLink}) {
    _newRoomIsJoin = isJoin;
    _activeSection = AppSection.newRoom;
    _destination = isJoin
        ? JoinRoomDestination(initialCodeOrLink: initialCodeOrLink)
        : const CreateRoomDestination();
    notifyListeners();
  }

  void openCreate() {
    _newRoomIsJoin = false;
    _activeSection = AppSection.newRoom;
    _destination = const CreateRoomDestination();
    notifyListeners();
  }

  void openJoin({String? initialCodeOrLink}) {
    _newRoomIsJoin = true;
    _activeSection = AppSection.newRoom;
    _destination = JoinRoomDestination(initialCodeOrLink: initialCodeOrLink);
    notifyListeners();
  }

  void openChat(String roomId) {
    _activeSection = AppSection.chats;
    _destination = ChatDestination(roomId: roomId);
    notifyListeners();
  }

  void openSafetyNumber() {
    _destination = const SafetyNumberDestination();
    notifyListeners();
  }

  void openSettings() {
    _activeSection = AppSection.settings;
    _destination = const SettingsDestination();
    notifyListeners();
  }

  void openWelcome() {
    _activeSection = AppSection.chats;
    _destination = const WelcomeDestination();
    notifyListeners();
  }

  /// Extracts ONLY the room ID from either a raw 6/10-char code or an invite URI.
  /// Any `server=` or host parameters are intentionally discarded.
  static String? extractRoomId(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    final codeRegex = RegExp(r'^[a-zA-Z0-9]{6}$|^[a-zA-Z0-9]{10}$');
    if (codeRegex.hasMatch(trimmed)) {
      return trimmed.toUpperCase();
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    final params = Map<String, String>.from(uri.queryParameters);
    if (uri.fragment.isNotEmpty && uri.fragment.contains('?')) {
      final fragParts = uri.fragment.split('?');
      if (fragParts.length > 1) {
        final fragUri = Uri.tryParse('?${fragParts[1]}');
        if (fragUri != null) {
          params.addAll(fragUri.queryParameters);
        }
      }
    }

    final room = params['room']?.trim().toUpperCase();
    if (room != null && RegExp(r'^[A-Z0-9_-]{4,32}$').hasMatch(room)) {
      return room;
    }
    return null;
  }
}
