import 'dart:async';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'app_config.dart';
import 'app_logger.dart';

class SignalingService {
  io.Socket? _socket;

  @visibleForTesting
  io.Socket? get debugSocket => _socket;

  final _connectionController = StreamController<bool>.broadcast();
  final _peerJoinedController = StreamController<Map<String, dynamic>>.broadcast();
  final _peerLeftController = StreamController<String>.broadcast();
  final _signalController = StreamController<Map<String, dynamic>>.broadcast();
  final _relayedMessageController = StreamController<Map<String, dynamic>>.broadcast();
  final _roomDestroyedController = StreamController<String>.broadcast();
  final _peerReconnectedController = StreamController<Map<String, dynamic>>.broadcast();
  final _reconnectionRegisteredController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<Map<String, dynamic>> get peerJoinedStream => _peerJoinedController.stream;
  Stream<String> get peerLeftStream => _peerLeftController.stream;
  Stream<Map<String, dynamic>> get signalStream => _signalController.stream;
  Stream<Map<String, dynamic>> get relayedMessageStream =>
      _relayedMessageController.stream;
  Stream<String> get roomDestroyedStream => _roomDestroyedController.stream;
  Stream<Map<String, dynamic>> get peerReconnectedStream =>
      _peerReconnectedController.stream;
  Stream<Map<String, dynamic>> get reconnectionRegisteredStream =>
      _reconnectionRegisteredController.stream;

  bool get isConnected => _socket?.connected ?? false;
  String? get socketId => _socket?.id;

  void connect() {
    final existing = _socket;
    if (existing != null) {
      if (!existing.connected) {
        existing.connect();
      }
      return;
    }

    final target = AppConfig.resolveSocketTarget();
    AppLogger.debug('Connecting to relay transport');

    final builder = io.OptionBuilder()
        // Same-origin HTTP rewrites (e.g. /realtime on Vercel) cannot upgrade to WebSocket,
        // so stay on HTTP long-polling when a proxy path is configured.
        .setTransports(target.path != null ? ['polling'] : ['websocket', 'polling'])
        .disableAutoConnect();

    if (target.path != null) {
      builder.setPath(target.path!);
    }

    final options = builder.build();
    if (target.path != null) {
      // Disable trailing slash when proxied via /realtime so cleanUrls rewrites match reliably.
      options['addTrailingSlash'] = false;
    }

    _socket = io.io(target.origin, options);

    _socket!.onConnect((_) {
      AppLogger.debug('Relay connection established');
      _connectionController.add(true);
    });

    _socket!.onDisconnect((_) {
      AppLogger.debug('Relay connection closed');
      _connectionController.add(false);
    });

    _socket!.onConnectError((err) {
      AppLogger.warn('Relay connection error (${err.runtimeType})');
      _connectionController.add(false);
    });

    _socket!.on('peer-joined', (data) {
      AppLogger.debug('Relay event: peer-joined');
      if (data != null) {
        _peerJoinedController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('peer-left', (data) {
      AppLogger.debug('Relay event: peer-left');
      if (data != null) {
        _peerLeftController.add(data['socketId']?.toString() ?? '');
      }
    });

    _socket!.on('peer-reconnected', (data) {
      AppLogger.debug('Relay event: peer-reconnected');
      if (data != null) {
        _peerReconnectedController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('signal', (data) {
      if (data != null) {
        _signalController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('relayed-message', (data) {
      if (data != null) {
        _relayedMessageController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room-destroyed', (data) {
      AppLogger.debug('Relay event: room-destroyed');
      if (data != null) {
        _roomDestroyedController.add(data['roomId']?.toString() ?? '');
      }
    });

    _socket!.on('reconnection-registered', (data) {
      AppLogger.debug('Relay event: reconnection-registered');
      if (data != null) {
        _reconnectionRegisteredController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.connect();
  }

  Future<Map<String, dynamic>> createRoom({
    required int roomExpirationMinutes,
    required int messageExpirationMinutes,
    required String x25519PublicKey,
    required String ed25519PublicKey,
    String? signature,
    String? customRoomId,
  }) {
    final completer = Completer<Map<String, dynamic>>();

    if (_socket == null || !_socket!.connected) {
      return Future.value({
        'success': false,
        'error': 'Not connected to secure relay',
      });
    }

    final config = {
      'roomExpirationMinutes': roomExpirationMinutes,
      'messageExpirationMinutes': messageExpirationMinutes,
      'x25519PublicKey': x25519PublicKey,
      'ed25519PublicKey': ed25519PublicKey,
      'signature': ?signature,
      'customRoomId': ?customRoomId,
    };

    _socket!.emitWithAck('create-room', config, ack: (response) {
      completer.complete(Map<String, dynamic>.from(response as Map));
    });

    return completer.future;
  }

  Future<Map<String, dynamic>> joinRoom({
    required String roomId,
    required String x25519PublicKey,
    required String ed25519PublicKey,
    String? signature,
  }) {
    final completer = Completer<Map<String, dynamic>>();

    if (_socket == null || !_socket!.connected) {
      return Future.value({
        'success': false,
        'error': 'Not connected to secure relay',
      });
    }

    final data = {
      'roomId': roomId.trim().toUpperCase(),
      'x25519PublicKey': x25519PublicKey,
      'ed25519PublicKey': ed25519PublicKey,
      'signature': ?signature,
    };

    _socket!.emitWithAck('join-room', data, ack: (response) {
      completer.complete(Map<String, dynamic>.from(response as Map));
    });

    return completer.future;
  }

  void sendSignal({
    required String roomId,
    required String targetSocketId,
    required Map<String, dynamic> signalData,
  }) {
    if (_socket == null || !_socket!.connected) return;

    _socket!.emit('signal', {
      'roomId': roomId,
      'targetSocketId': targetSocketId,
      'signalData': signalData,
    });
  }

  void sendRelayedMessage({
    required String roomId,
    required String encryptedPayload,
  }) {
    if (_socket == null || !_socket!.connected) return;

    _socket!.emit('relay-message', {
      'roomId': roomId,
      'encryptedPayload': encryptedPayload,
    });
  }

  void destroyRoom(String roomId) {
    if (_socket == null || !_socket!.connected) return;
    _socket!.emit('destroy-room', {'roomId': roomId});
  }

  Future<Map<String, dynamic>> registerReconnection({
    required String roomId,
    required String reconnectCode,
    required String deviceId,
  }) {
    final completer = Completer<Map<String, dynamic>>();

    if (_socket == null || !_socket!.connected) {
      return Future.value({
        'success': false,
        'error': 'Not connected to secure relay',
      });
    }

    final data = {
      'roomId': roomId.trim().toUpperCase(),
      'reconnectCode': reconnectCode.trim().toUpperCase(),
      'deviceId': deviceId,
    };

    _socket!.emitWithAck('register-reconnection', data, ack: (response) {
      completer.complete(Map<String, dynamic>.from(response as Map));
    });

    return completer.future;
  }

  Future<Map<String, dynamic>> reconnectRoom({
    required String reconnectCode,
    required String deviceId,
    required String x25519PublicKey,
    required String ed25519PublicKey,
    required String signature,
  }) {
    final completer = Completer<Map<String, dynamic>>();

    if (_socket == null || !_socket!.connected) {
      return Future.value({
        'success': false,
        'error': 'Not connected to secure relay',
      });
    }

    final data = {
      'reconnectCode': reconnectCode.trim().toUpperCase(),
      'deviceId': deviceId,
      'x25519PublicKey': x25519PublicKey,
      'ed25519PublicKey': ed25519PublicKey,
      'signature': signature,
    };

    _socket!.emitWithAck('reconnect-room', data, ack: (response) {
      completer.complete(Map<String, dynamic>.from(response as Map));
    });

    return completer.future;
  }

  void disconnect() {
    _socket?.disconnect();
    _socket = null;
  }

  void dispose() {
    _connectionController.close();
    _peerJoinedController.close();
    _peerLeftController.close();
    _signalController.close();
    _relayedMessageController.close();
    _roomDestroyedController.close();
    _peerReconnectedController.close();
    _reconnectionRegisteredController.close();
  }
}
