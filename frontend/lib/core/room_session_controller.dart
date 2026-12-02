import 'dart:async';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../models/message.dart';
import '../models/room.dart';
import '../models/trusted_contact.dart';
import 'app_config.dart';
import 'app_logger.dart';
import 'encryption_service.dart';
import 'signaling_service.dart';
import 'storage_service.dart';
import 'webrtc_service.dart';

enum SessionStatus {
  idle,
  connectingRelay,
  creatingRoom,
  joiningRoom,
  waitingForPeer,
  negotiatingEncryption,
  handshakeComplete,
  disconnected,
  error
}

class RoomSessionController extends ChangeNotifier {
  final EncryptionService _encryption;
  final SignalingService _signaling;
  final WebRTCService _webrtc;
  final StorageService _storage;

  Room? activeRoom;
  List<Message> messages = [];
  SessionStatus status = SessionStatus.idle;
  String? errorMessage;
  bool isWebRTCOpen = false;
  int? latency;

  // Verification state
  bool isPeerVerified = false;
  bool isSafetyVerified = false;
  bool isKeyMismatch = false;
  String? matchedContactName;
  String? expectedEd25519Key;
  String? myIdentityPublicKeyHex;

  SimpleKeyPair? _myX25519KeyPair;
  SimpleKeyPair? _myEd25519KeyPair;

  StreamSubscription? _sigConnSub;
  StreamSubscription? _sigPeerJoinedSub;
  StreamSubscription? _sigPeerLeftSub;
  StreamSubscription? _sigSignalSub;
  StreamSubscription? _sigRelaySub;
  StreamSubscription? _sigRoomDestroyedSub;
  StreamSubscription? _sigPeerReconnectedSub;
  StreamSubscription? _sigReconRegSub;

  StreamSubscription? _webRTCMessageSub;
  StreamSubscription? _webRTCChannelSub;
  Timer? _connectTimeoutTimer;

  RoomSessionController({
    EncryptionService? encryption,
    SignalingService? signaling,
    WebRTCService? webrtc,
    StorageService? storage,
  })  : _encryption = encryption ?? EncryptionService(),
        _signaling = signaling ?? SignalingService(),
        _webrtc = webrtc ?? WebRTCService(),
        _storage = storage ?? StorageService() {
    _setupRelayStreams();
    _setupWebRTCStreams();
  }

  StorageService get storage => _storage;

  Future<String> getOrCreateIdentityPublicKeyHex() async {
    final pair = await _getOrCreateMyEd25519KeyPair();
    final pubHex = await _encryption.getPublicKeyHex(pair);
    myIdentityPublicKeyHex = pubHex;
    notifyListeners();
    return pubHex;
  }

  void _setupRelayStreams() {
    _sigPeerJoinedSub = _signaling.peerJoinedStream.listen((data) async {
      AppLogger.debug('Peer joined relay session');
      await _handlePeerJoined(data);
    });

    _sigPeerLeftSub = _signaling.peerLeftStream.listen((_) {
      AppLogger.debug('Peer left relay session');
      _addSystemMessage('Peer disconnected from secure relay.');
      isWebRTCOpen = false;
      notifyListeners();
    });

    _sigSignalSub = _signaling.signalStream.listen((data) async {
      final senderSocketId = data['senderSocketId'];
      final signalData = data['signalData'];
      if (activeRoom == null || senderSocketId == null || signalData == null) {
        return;
      }

      if (signalData['type'] == 'offer') {
        await _webrtc.handleIncomingSignal(signalData);
        final answer = await _webrtc.createAnswerAndSetLocal();
        _signaling.sendSignal(
          roomId: activeRoom!.id,
          targetSocketId: senderSocketId,
          signalData: answer,
        );
      } else {
        await _webrtc.handleIncomingSignal(signalData);
      }
    });

    _sigRelaySub = _signaling.relayedMessageStream.listen((data) async {
      AppLogger.debug('Received encrypted relay fallback packet');
      await _handleIncomingEncryptedPayload(data['encryptedPayload']);
    });

    _sigRoomDestroyedSub = _signaling.roomDestroyedStream.listen((roomId) {
      if (activeRoom?.id == roomId) {
        _handleRoomTermination('Room expired or was destroyed by peer.');
      }
    });

    _sigConnSub = _signaling.connectionStream.listen((connected) async {
      if (connected && activeRoom != null) {
        AppLogger.debug('Relay reconnected; attempting session recovery');
        await _rejoinActiveRoom();
      }
    });

    _sigPeerReconnectedSub =
        _signaling.peerReconnectedStream.listen((data) async {
      AppLogger.debug('Peer reconnected on relay');
      await _handlePeerReconnected(data);
    });

    _sigReconRegSub =
        _signaling.reconnectionRegisteredStream.listen((data) async {
      final reconnectCode = data['reconnectCode']?.toString();
      AppLogger.debug('Reconnection pairing locked');
      _addSystemMessage(
        'Reconnection passcode locked. Both devices can now reconnect quickly.',
      );

      if (reconnectCode != null &&
          activeRoom != null &&
          activeRoom!.peerEd25519PublicKeyHex != null) {
        await _storage.updateContactPasscode(
          activeRoom!.peerEd25519PublicKeyHex!,
          reconnectCode,
        );
      }
    });
  }

  void _setupWebRTCStreams() {
    _webRTCMessageSub = _webrtc.messageStream.listen((payload) async {
      await _handleIncomingEncryptedPayload(payload);
    });

    _webRTCChannelSub = _webrtc.channelStateStream.listen((state) {
      isWebRTCOpen = (state == RTCDataChannelState.RTCDataChannelOpen);
      if (isWebRTCOpen) {
        _addSystemMessage('Direct peer-to-peer encrypted channel active.');
      }
      notifyListeners();
    });
  }

  Future<void> createRoom({
    required int roomExpirationMinutes,
    required int messageExpirationMinutes,
    String? customRoomId,
  }) async {
    try {
      _updateStatus(SessionStatus.connectingRelay);
      _signaling.connect();

      await _waitForRelayConnection();

      _updateStatus(SessionStatus.creatingRoom);

      _myX25519KeyPair = await _encryption.generateX25519KeyPair();
      _myEd25519KeyPair = await _getOrCreateMyEd25519KeyPair();

      final myX25519Hex = await _encryption.getPublicKeyHex(_myX25519KeyPair!);
      final myEd25519Hex = await _encryption.getPublicKeyHex(_myEd25519KeyPair!);
      myIdentityPublicKeyHex = myEd25519Hex;
      final signature =
          await _encryption.signMessage(myX25519Hex, _myEd25519KeyPair!);

      final response = await _signaling.createRoom(
        roomExpirationMinutes: roomExpirationMinutes,
        messageExpirationMinutes: messageExpirationMinutes,
        x25519PublicKey: myX25519Hex,
        ed25519PublicKey: myEd25519Hex,
        signature: signature,
        customRoomId: customRoomId,
      );

      if (response['success'] == true) {
        final roomId = response['roomId'];
        final expirationTime =
            DateTime.fromMillisecondsSinceEpoch(response['expirationTime']);

        final myX25519PrivHex =
            await _encryption.getPrivateKeyHex(_myX25519KeyPair!);
        final myEd25519PrivHex =
            await _encryption.getPrivateKeyHex(_myEd25519KeyPair!);

        activeRoom = Room(
          id: roomId,
          expirationTime: expirationTime,
          messageExpirationMinutes: messageExpirationMinutes,
          isHost: true,
          myX25519PublicKeyHex: myX25519Hex,
          myEd25519PublicKeyHex: myEd25519Hex,
          myX25519PrivateKeyHex: myX25519PrivHex,
          myEd25519PrivateKeyHex: myEd25519PrivHex,
        );

        messages = [];
        isPeerVerified = false;
        isSafetyVerified = false;
        isKeyMismatch = false;
        matchedContactName = null;
        await _storage.saveRoom(activeRoom!);
        _addSystemMessage('Room created. Waiting for peer to join...');
        _updateStatus(SessionStatus.waitingForPeer);
      } else {
        throw Exception(
          response['error'] ?? 'Unable to create room on secure relay',
        );
      }
    } catch (e) {
      _handleError('Failed to create room: ${e.toString()}');
    }
  }

  Future<void> joinRoom({
    required String roomId,
    String? expectedEd25519PublicKeyHex,
  }) async {
    try {
      if (expectedEd25519PublicKeyHex != null) {
        expectedEd25519Key = expectedEd25519PublicKeyHex;
      }
      _updateStatus(SessionStatus.connectingRelay);
      _signaling.connect();

      await _waitForRelayConnection();

      _updateStatus(SessionStatus.joiningRoom);

      _myX25519KeyPair = await _encryption.generateX25519KeyPair();
      _myEd25519KeyPair = await _getOrCreateMyEd25519KeyPair();

      final myX25519Hex = await _encryption.getPublicKeyHex(_myX25519KeyPair!);
      final myEd25519Hex = await _encryption.getPublicKeyHex(_myEd25519KeyPair!);
      myIdentityPublicKeyHex = myEd25519Hex;
      final signature =
          await _encryption.signMessage(myX25519Hex, _myEd25519KeyPair!);

      final response = await _signaling.joinRoom(
        roomId: roomId,
        x25519PublicKey: myX25519Hex,
        ed25519PublicKey: myEd25519Hex,
        signature: signature,
      );

      if (response['success'] == true) {
        final expirationTime =
            DateTime.fromMillisecondsSinceEpoch(response['expirationTime']);
        final messageExpirationMinutes = response['messageExpirationMinutes'];

        final myX25519PrivHex =
            await _encryption.getPrivateKeyHex(_myX25519KeyPair!);
        final myEd25519PrivHex =
            await _encryption.getPrivateKeyHex(_myEd25519KeyPair!);

        activeRoom = Room(
          id: roomId.trim().toUpperCase(),
          expirationTime: expirationTime,
          messageExpirationMinutes: messageExpirationMinutes,
          isHost: false,
          myX25519PublicKeyHex: myX25519Hex,
          myEd25519PublicKeyHex: myEd25519Hex,
          myX25519PrivateKeyHex: myX25519PrivHex,
          myEd25519PrivateKeyHex: myEd25519PrivHex,
        );

        messages = [];
        isPeerVerified = false;
        isSafetyVerified = false;
        isKeyMismatch = false;
        matchedContactName = null;
        _addSystemMessage('Joined room. Performing key handshake...');
        _updateStatus(SessionStatus.negotiatingEncryption);

        final hostPeer = response['peer'];
        if (hostPeer != null) {
          final hostX25519Hex = hostPeer['x25519PublicKey'];
          final hostEd25519Hex = hostPeer['ed25519PublicKey'];
          final hostSignature = hostPeer['signature'];

          await _verifyPeerHandshake(
            peerX25519Hex: hostX25519Hex,
            peerEd25519Hex: hostEd25519Hex,
            peerSignatureHex: hostSignature,
          );

          activeRoom!.peerX25519PublicKeyHex = hostX25519Hex;
          activeRoom!.peerEd25519PublicKeyHex = hostEd25519Hex;

          final sharedSecret =
              await _encryption.performECDH(_myX25519KeyPair!, hostX25519Hex);
          final derivedKey = await _encryption.deriveSymmetricKey(sharedSecret);
          activeRoom!.symmetricKey = derivedKey;

          await _storage.saveRoom(activeRoom!);
          _addSystemMessage(
            'Handshake complete. End-to-end encryption established.',
          );
          _updateStatus(SessionStatus.handshakeComplete);

          await _webrtc.initialize(
            roomId: activeRoom!.id,
            targetSocketId: hostPeer['socketId'],
            signaling: _signaling,
            isHost: false,
          );
        } else {
          throw Exception('Joined room but peer was absent.');
        }
      } else {
        throw Exception(
          response['error'] ?? 'Secure relay rejected room join',
        );
      }
    } catch (e) {
      _handleError(e.toString());
    }
  }

  Future<void> _rejoinActiveRoom() async {
    if (activeRoom == null) return;
    try {
      final myX25519Hex = activeRoom!.myX25519PublicKeyHex;
      final myEd25519Hex = activeRoom!.myEd25519PublicKeyHex;

      if (_myEd25519KeyPair == null) {
        AppLogger.warn('Identity key missing during session recovery');
        return;
      }

      final signature =
          await _encryption.signMessage(myX25519Hex, _myEd25519KeyPair!);

      final response = await _signaling.joinRoom(
        roomId: activeRoom!.id,
        x25519PublicKey: myX25519Hex,
        ed25519PublicKey: myEd25519Hex,
        signature: signature,
      );

      if (response['success'] == true) {
        AppLogger.debug('Recovered active room connection');

        final peer = response['peer'];
        if (peer != null) {
          final peerSocketId = peer['socketId'];
          final peerX25519Hex = peer['x25519PublicKey'];
          final peerEd25519Hex = peer['ed25519PublicKey'];

          activeRoom!.peerX25519PublicKeyHex = peerX25519Hex;
          activeRoom!.peerEd25519PublicKeyHex = peerEd25519Hex;

          await _webrtc.initialize(
            roomId: activeRoom!.id,
            targetSocketId: peerSocketId,
            signaling: _signaling,
            isHost: activeRoom!.isHost,
          );
        }
      }
    } catch (e) {
      AppLogger.error('Error recovering active room', e);
    }
  }

  Future<Map<String, dynamic>> registerReconnection(String passcode) async {
    if (activeRoom == null) {
      return {'success': false, 'error': 'No active room.'};
    }
    try {
      final deviceId = await _storage.getOrCreateDeviceId();
      final result = await _signaling.registerReconnection(
        roomId: activeRoom!.id,
        reconnectCode: passcode,
        deviceId: deviceId,
      );
      return result;
    } catch (e) {
      AppLogger.error('Failed to register reconnection pairing', e);
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<void> reconnectWithPasscode({
    required String passcode,
    String? expectedEd25519PublicKeyHex,
  }) async {
    try {
      if (expectedEd25519PublicKeyHex != null) {
        expectedEd25519Key = expectedEd25519PublicKeyHex;
      }
      _updateStatus(SessionStatus.connectingRelay);
      _signaling.connect();

      await _waitForRelayConnection();

      _updateStatus(SessionStatus.joiningRoom);

      _myX25519KeyPair = await _encryption.generateX25519KeyPair();
      _myEd25519KeyPair = await _getOrCreateMyEd25519KeyPair();

      final myX25519Hex = await _encryption.getPublicKeyHex(_myX25519KeyPair!);
      final myEd25519Hex = await _encryption.getPublicKeyHex(_myEd25519KeyPair!);
      myIdentityPublicKeyHex = myEd25519Hex;
      final signature =
          await _encryption.signMessage(myX25519Hex, _myEd25519KeyPair!);
      final deviceId = await _storage.getOrCreateDeviceId();

      final response = await _signaling.reconnectRoom(
        reconnectCode: passcode,
        deviceId: deviceId,
        x25519PublicKey: myX25519Hex,
        ed25519PublicKey: myEd25519Hex,
        signature: signature,
      );

      if (response['success'] == true) {
        final normalizedRoomId =
            (response['roomId']?.toString() ?? passcode).trim().toUpperCase();
        final expirationTime =
            DateTime.fromMillisecondsSinceEpoch(response['expirationTime']);
        final messageExpirationMinutes = response['messageExpirationMinutes'];

        final myX25519PrivHex =
            await _encryption.getPrivateKeyHex(_myX25519KeyPair!);
        final myEd25519PrivHex =
            await _encryption.getPrivateKeyHex(_myEd25519KeyPair!);

        final peer = response['peer'];
        final isFirstArriver = peer == null;

        activeRoom = Room(
          id: normalizedRoomId,
          expirationTime: expirationTime,
          messageExpirationMinutes: messageExpirationMinutes,
          isHost: isFirstArriver,
          myX25519PublicKeyHex: myX25519Hex,
          myEd25519PublicKeyHex: myEd25519Hex,
          myX25519PrivateKeyHex: myX25519PrivHex,
          myEd25519PrivateKeyHex: myEd25519PrivHex,
        );

        messages = [];
        isPeerVerified = false;
        isSafetyVerified = false;
        isKeyMismatch = false;
        matchedContactName = null;
        _addSystemMessage('Reconnected. Performing key handshake...');
        _updateStatus(SessionStatus.negotiatingEncryption);

        if (peer != null) {
          final peerSocketId = peer['socketId'];
          final peerX25519Hex = peer['x25519PublicKey'];
          final peerEd25519Hex = peer['ed25519PublicKey'];
          final peerSignature = peer['signature'];

          await _verifyPeerHandshake(
            peerX25519Hex: peerX25519Hex,
            peerEd25519Hex: peerEd25519Hex,
            peerSignatureHex: peerSignature,
          );

          activeRoom!.peerX25519PublicKeyHex = peerX25519Hex;
          activeRoom!.peerEd25519PublicKeyHex = peerEd25519Hex;

          final sharedSecret =
              await _encryption.performECDH(_myX25519KeyPair!, peerX25519Hex);
          final derivedKey = await _encryption.deriveSymmetricKey(sharedSecret);
          activeRoom!.symmetricKey = derivedKey;

          await _storage.saveRoom(activeRoom!);
          _addSystemMessage(
            'Handshake complete. End-to-end encryption established.',
          );
          _updateStatus(SessionStatus.handshakeComplete);

          await _webrtc.initialize(
            roomId: normalizedRoomId,
            targetSocketId: peerSocketId,
            signaling: _signaling,
            isHost: false,
          );
        } else {
          await _storage.saveRoom(activeRoom!);
          _addSystemMessage('Waiting for peer to reconnect...');
          _updateStatus(SessionStatus.waitingForPeer);
        }
      } else {
        throw Exception(
          response['error'] ?? 'Secure relay rejected reconnection',
        );
      }
    } catch (e) {
      _handleError(e.toString());
    }
  }

  Future<void> _handlePeerReconnected(Map<String, dynamic> data) async {
    if (activeRoom == null) return;

    final newSocketId = data['newSocketId'];
    _addSystemMessage('Peer reconnected. Re-establishing secure channel...');

    await _webrtc.initialize(
      roomId: activeRoom!.id,
      targetSocketId: newSocketId,
      signaling: _signaling,
      isHost: activeRoom!.isHost,
    );

    notifyListeners();
  }

  Future<void> _handlePeerJoined(Map<String, dynamic> peerInfo) async {
    if (activeRoom == null) return;

    try {
      _updateStatus(SessionStatus.negotiatingEncryption);

      final peerSocketId = peerInfo['socketId'];
      final peerX25519Hex = peerInfo['x25519PublicKey'];
      final peerEd25519Hex = peerInfo['ed25519PublicKey'];
      final peerSignature = peerInfo['signature'];

      await _verifyPeerHandshake(
        peerX25519Hex: peerX25519Hex,
        peerEd25519Hex: peerEd25519Hex,
        peerSignatureHex: peerSignature,
      );

      activeRoom!.peerX25519PublicKeyHex = peerX25519Hex;
      activeRoom!.peerEd25519PublicKeyHex = peerEd25519Hex;

      final sharedSecret =
          await _encryption.performECDH(_myX25519KeyPair!, peerX25519Hex);
      final derivedKey = await _encryption.deriveSymmetricKey(sharedSecret);
      activeRoom!.symmetricKey = derivedKey;

      await _storage.saveRoom(activeRoom!);
      _addSystemMessage('Peer joined. End-to-end encryption established.');
      _updateStatus(SessionStatus.handshakeComplete);

      await _webrtc.initialize(
        roomId: activeRoom!.id,
        targetSocketId: peerSocketId,
        signaling: _signaling,
        isHost: true,
      );
    } catch (e) {
      _handleError('Handshake failure: ${e.toString()}');
    }
  }

  Future<SimpleKeyPair> _getOrCreateMyEd25519KeyPair() async {
    if (_myEd25519KeyPair != null) return _myEd25519KeyPair!;

    final privHex = await _storage.getMyEd25519PrivateKeyHex();
    final pubHex = await _storage.getMyEd25519PublicKeyHex();
    if (privHex != null &&
        pubHex != null &&
        privHex.isNotEmpty &&
        pubHex.isNotEmpty) {
      try {
        final pair = await _encryption.reconstructEd25519KeyPair(privHex, pubHex);
        _myEd25519KeyPair = pair;
        return pair;
      } catch (e) {
        AppLogger.warn('Failed to reconstruct saved identity key');
      }
    }

    final keyPair = await _encryption.generateEd25519KeyPair();
    final newPrivHex = await _encryption.getPrivateKeyHex(keyPair);
    final newPubHex = await _encryption.getPublicKeyHex(keyPair);
    await _storage.saveMyEd25519Keys(newPrivHex, newPubHex);
    _myEd25519KeyPair = keyPair;
    return keyPair;
  }

  Future<void> _verifyPeerHandshake({
    required String peerX25519Hex,
    required String peerEd25519Hex,
    required String? peerSignatureHex,
  }) async {
    if (peerSignatureHex == null) {
      isPeerVerified = false;
      _addSystemMessage(
        'Security warning: Peer signature is missing from handshake.',
      );
      return;
    }

    final verified = await _encryption.verifySignature(
      peerX25519Hex,
      peerSignatureHex,
      peerEd25519Hex,
    );

    isPeerVerified = verified;
    if (!verified) {
      isKeyMismatch = true;
      _addSystemMessage(
        'CRITICAL SECURITY ERROR: Handshake signature verification failed!',
      );
      return;
    }

    final contacts = await _storage.getTrustedContacts();
    final matched =
        contacts.where((c) => c.ed25519PublicKeyHex == peerEd25519Hex).toList();

    if (matched.isNotEmpty) {
      matchedContactName = matched.first.nickname;
      isSafetyVerified = true;
      isKeyMismatch = false;
      _addSystemMessage(
        "Identity verified: connected to trusted contact '$matchedContactName'.",
      );
    } else {
      matchedContactName = null;
      isSafetyVerified = false;
      if (expectedEd25519Key != null && expectedEd25519Key != peerEd25519Hex) {
        isKeyMismatch = true;
        _addSystemMessage(
          'CRITICAL SECURITY WARNING: Pinned identity key mismatch detected!',
        );
      } else {
        isKeyMismatch = false;
        _addSystemMessage(
          'Connected to unverified peer. Compare safety numbers to confirm identity.',
        );
      }
    }
  }

  void markSafetyVerified() {
    isSafetyVerified = true;
    isKeyMismatch = false;
    _addSystemMessage('Safety number comparison confirmed.');
    notifyListeners();
  }

  void flagSafetyMismatch() {
    isKeyMismatch = true;
    isSafetyVerified = false;
    _addSystemMessage(
      'CRITICAL SECURITY WARNING: Safety number mismatch detected!',
    );
    notifyListeners();
  }

  Future<void> trustActivePeer(String nickname) async {
    if (activeRoom == null ||
        activeRoom!.peerEd25519PublicKeyHex == null ||
        activeRoom!.peerX25519PublicKeyHex == null) {
      return;
    }

    final existingContacts = await _storage.getTrustedContacts();
    final existing = existingContacts
        .where((c) => c.ed25519PublicKeyHex == activeRoom!.peerEd25519PublicKeyHex)
        .toList();

    final contact = TrustedContact(
      nickname: nickname,
      x25519PublicKeyHex: activeRoom!.peerX25519PublicKeyHex!,
      ed25519PublicKeyHex: activeRoom!.peerEd25519PublicKeyHex!,
      addedAt: DateTime.now(),
      reconnectPasscode:
          existing.isNotEmpty ? existing.first.reconnectPasscode : null,
    );
    await _storage.saveTrustedContact(contact);
    matchedContactName = nickname;
    isPeerVerified = true;
    isSafetyVerified = true;
    notifyListeners();
  }

  Future<void> removeContact(String ed25519KeyHex) async {
    await _storage.removeTrustedContact(ed25519KeyHex);
    if (activeRoom?.peerEd25519PublicKeyHex == ed25519KeyHex) {
      matchedContactName = null;
      isSafetyVerified = false;
    }
    notifyListeners();
  }

  Future<void> sendMessage(String text) async {
    if (activeRoom == null || activeRoom!.symmetricKey == null) return;

    final messageId = const Uuid().v4();
    final message = Message(
      id: messageId,
      roomId: activeRoom!.id,
      senderId: 'me',
      text: text,
      timestamp: DateTime.now(),
    );

    messages.add(message);
    await _storage.saveMessage(message);
    notifyListeners();

    final encryptedPayload = await _encryption.encryptChaCha20Poly1305(
      text,
      activeRoom!.symmetricKey!,
    );

    bool sentWebRTC = false;
    if (isWebRTCOpen) {
      sentWebRTC = await _webrtc.sendData(encryptedPayload);
    }

    if (!sentWebRTC) {
      AppLogger.debug('Transmitting encrypted payload via secure relay');
      _signaling.sendRelayedMessage(
        roomId: activeRoom!.id,
        encryptedPayload: encryptedPayload,
      );
    }
  }

  int expireOldMessages(int expirationMinutes) {
    if (expirationMinutes <= 0) return 0;
    final now = DateTime.now();
    final beforeCount = messages.length;
    messages.removeWhere(
      (m) => !m.isSystem && now.difference(m.timestamp).inMinutes >= expirationMinutes,
    );
    final removed = beforeCount - messages.length;
    if (removed > 0) {
      AppLogger.debug('Expired $removed local messages');
      notifyListeners();
    }
    return removed;
  }

  Future<void> _handleIncomingEncryptedPayload(String payload) async {
    if (activeRoom == null || activeRoom!.symmetricKey == null) return;

    try {
      final decryptedText = await _encryption.decryptChaCha20Poly1305(
        payload,
        activeRoom!.symmetricKey!,
      );

      if (decryptedText.startsWith('__ping__:')) {
        final timestampStr = decryptedText.substring(9);
        await _sendPong(timestampStr);
        return;
      }

      if (decryptedText.startsWith('__pong__:')) {
        final timestampStr = decryptedText.substring(9);
        final sentTimeMs = int.tryParse(timestampStr) ?? 0;
        if (sentTimeMs > 0) {
          latency = DateTime.now().millisecondsSinceEpoch - sentTimeMs;
          notifyListeners();
        }
        return;
      }

      final message = Message(
        id: const Uuid().v4(),
        roomId: activeRoom!.id,
        senderId: 'peer',
        text: decryptedText,
        timestamp: DateTime.now(),
      );

      messages.add(message);
      await _storage.saveMessage(message);
      notifyListeners();
    } catch (e) {
      AppLogger.warn('Failed to decrypt incoming payload');
    }
  }

  Future<void> sendPing() async {
    if (activeRoom == null || activeRoom!.symmetricKey == null) return;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await _sendSilentPayload('__ping__:$timestamp');
  }

  Future<void> _sendPong(String timestampStr) async {
    await _sendSilentPayload('__pong__:$timestampStr');
  }

  Future<void> _sendSilentPayload(String text) async {
    if (activeRoom == null || activeRoom!.symmetricKey == null) return;
    try {
      final encryptedPayload = await _encryption.encryptChaCha20Poly1305(
        text,
        activeRoom!.symmetricKey!,
      );

      bool sentWebRTC = false;
      if (isWebRTCOpen) {
        sentWebRTC = await _webrtc.sendData(encryptedPayload);
      }

      if (!sentWebRTC) {
        _signaling.sendRelayedMessage(
          roomId: activeRoom!.id,
          encryptedPayload: encryptedPayload,
        );
      }
    } catch (e) {
      AppLogger.warn('Failed to transmit latency probe');
    }
  }

  void _addSystemMessage(String text) {
    if (activeRoom == null) return;

    final systemMessage = Message(
      id: const Uuid().v4(),
      roomId: activeRoom!.id,
      senderId: 'system',
      text: text,
      timestamp: DateTime.now(),
      isSystem: true,
    );
    messages.add(systemMessage);
    notifyListeners();
  }

  Future<void> destroyActiveRoom() async {
    if (activeRoom == null) return;

    AppLogger.debug('Destroying active room');
    _signaling.destroyRoom(activeRoom!.id);
    await _handleRoomTermination('Room permanently shredded and destroyed.');
  }

  Future<void> _handleRoomTermination(String reasonMessage) async {
    final roomId = activeRoom?.id;

    await _webrtc.close();
    _signaling.disconnect();
    isWebRTCOpen = false;
    latency = null;

    if (roomId != null) {
      await _storage.deleteRoomData(roomId);
    }

    activeRoom = null;
    _myX25519KeyPair = null;
    isPeerVerified = false;
    isSafetyVerified = false;
    isKeyMismatch = false;
    matchedContactName = null;
    expectedEd25519Key = null;

    _updateStatus(SessionStatus.disconnected);
    errorMessage = reasonMessage;
    notifyListeners();
  }

  Future<void> preWarmRelay() async {
    try {
      final uri = AppConfig.resolveHealthUri();
      if (uri == null) return;
      AppLogger.debug('Pre-warming relay health check');
      final client = http.Client();
      unawaited(
        client.get(uri).timeout(const Duration(seconds: 12)).then((_) {
          client.close();
        }).catchError((_) {
          client.close();
        }),
      );
    } catch (e) {
      AppLogger.warn('Relay pre-warm skipped');
    }
  }

  Future<void> _waitForRelayConnection() {
    final completer = Completer<void>();
    if (_signaling.isConnected) {
      completer.complete();
      return completer.future;
    }

    StreamSubscription? sub;
    sub = _signaling.connectionStream.listen((connected) {
      if (connected) {
        _connectTimeoutTimer?.cancel();
        sub?.cancel();
        if (!completer.isCompleted) completer.complete();
      }
    });

    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = Timer(const Duration(seconds: 45), () {
      sub?.cancel();
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException(
            'Connection timed out after 45 seconds. Please check your network and try again.',
          ),
        );
      }
    });

    return completer.future;
  }

  void _updateStatus(SessionStatus newStatus) {
    status = newStatus;
    notifyListeners();
  }

  void _handleError(String msg) {
    AppLogger.error('Session controller error');
    status = SessionStatus.error;
    errorMessage = msg;
    _webrtc.close();
    _signaling.disconnect();
    isWebRTCOpen = false;
    notifyListeners();
  }

  Future<void> loadRecentRoomMessages(Room room) async {
    activeRoom = room;
    messages = await _storage.getMessages(room.id);
    status = SessionStatus.handshakeComplete;

    if (room.myX25519PrivateKeyHex != null &&
        room.myEd25519PrivateKeyHex != null) {
      try {
        _myX25519KeyPair = await _encryption.reconstructX25519KeyPair(
          room.myX25519PrivateKeyHex!,
          room.myX25519PublicKeyHex,
        );
        _myEd25519KeyPair = await _encryption.reconstructEd25519KeyPair(
          room.myEd25519PrivateKeyHex!,
          room.myEd25519PublicKeyHex,
        );
      } catch (e) {
        AppLogger.warn('Could not reconstruct room session keys');
      }
    }

    final contacts = await _storage.getTrustedContacts();
    final matched = contacts
        .where((c) => c.ed25519PublicKeyHex == room.peerEd25519PublicKeyHex)
        .toList();
    if (matched.isNotEmpty) {
      matchedContactName = matched.first.nickname;
      isPeerVerified = true;
      isSafetyVerified = true;
    } else {
      matchedContactName = null;
      isPeerVerified = room.peerEd25519PublicKeyHex != null;
      isSafetyVerified = false;
    }

    AppLogger.debug('Re-connecting relay for active session');
    _signaling.connect();

    notifyListeners();
  }

  @override
  void dispose() {
    _sigConnSub?.cancel();
    _sigPeerJoinedSub?.cancel();
    _sigPeerReconnectedSub?.cancel();
    _sigReconRegSub?.cancel();
    _sigPeerLeftSub?.cancel();
    _sigSignalSub?.cancel();
    _sigRelaySub?.cancel();
    _sigRoomDestroyedSub?.cancel();

    _connectTimeoutTimer?.cancel();
    _webRTCMessageSub?.cancel();
    _webRTCChannelSub?.cancel();

    _signaling.dispose();
    _webrtc.dispose();
    super.dispose();
  }
}
