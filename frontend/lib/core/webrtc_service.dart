import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'app_logger.dart';
import 'signaling_service.dart';

class WebRTCService {
  RTCPeerConnection? _peerConnection;
  RTCDataChannel? _dataChannel;
  final List<RTCIceCandidate> _queuedCandidates = [];

  final _connectionStateController =
      StreamController<RTCPeerConnectionState>.broadcast();
  final _messageController = StreamController<String>.broadcast();
  final _channelStateController =
      StreamController<RTCDataChannelState>.broadcast();

  Stream<RTCPeerConnectionState> get connectionStateStream =>
      _connectionStateController.stream;
  Stream<String> get messageStream => _messageController.stream;
  Stream<RTCDataChannelState> get channelStateStream =>
      _channelStateController.stream;

  bool get isDataChannelOpen =>
      _dataChannel?.state == RTCDataChannelState.RTCDataChannelOpen;

  final Map<String, dynamic> _config = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
    ]
  };

  final Map<String, dynamic> _constraints = {
    'mandatory': {},
    'optional': [
      {'DtlsSrtpKeyAgreement': true},
    ]
  };

  Future<void> initialize({
    required String roomId,
    required String targetSocketId,
    required SignalingService signaling,
    required bool isHost,
  }) async {
    await close();

    AppLogger.debug('Initializing WebRTC peer connection');
    _peerConnection = await createPeerConnection(_config, _constraints);

    _peerConnection!.onIceCandidate = (candidate) {
      AppLogger.debug('WebRTC local ICE candidate generated');
      signaling.sendSignal(
        roomId: roomId,
        targetSocketId: targetSocketId,
        signalData: {
          'type': 'candidate',
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      );
    };

    _peerConnection!.onConnectionState = (state) {
      AppLogger.debug('WebRTC connection state updated: ${state.name}');
      _connectionStateController.add(state);
    };

    if (isHost) {
      AppLogger.debug('WebRTC initiator creating ordered data channel');
      final init = RTCDataChannelInit()..ordered = true;
      _dataChannel = await _peerConnection!.createDataChannel('chat', init);
      _setupDataChannelListeners();

      final offer = await _peerConnection!.createOffer();
      await _peerConnection!.setLocalDescription(offer);

      signaling.sendSignal(
        roomId: roomId,
        targetSocketId: targetSocketId,
        signalData: {
          'type': 'offer',
          'sdp': offer.sdp,
        },
      );
    } else {
      _peerConnection!.onDataChannel = (channel) {
        AppLogger.debug('WebRTC responder received data channel');
        _dataChannel = channel;
        _setupDataChannelListeners();
      };
    }
  }

  void _setupDataChannelListeners() {
    if (_dataChannel == null) return;

    _dataChannel!.onDataChannelState = (state) {
      AppLogger.debug('WebRTC data channel state updated: ${state.name}');
      _channelStateController.add(state);
    };

    _dataChannel!.onMessage = (message) {
      if (message.isBinary) {
        return;
      }
      _messageController.add(message.text);
    };
  }

  Future<void> _processQueuedCandidates() async {
    for (final candidate in _queuedCandidates) {
      try {
        await _peerConnection!.addCandidate(candidate);
      } catch (e) {
        AppLogger.warn('Failed to apply queued ICE candidate');
      }
    }
    _queuedCandidates.clear();
  }

  Future<void> handleIncomingSignal(Map<String, dynamic> data) async {
    if (_peerConnection == null) return;

    final type = data['type'];
    if (type == 'offer') {
      final sdp = data['sdp'];
      await _peerConnection!
          .setRemoteDescription(RTCSessionDescription(sdp, 'offer'));
      await _processQueuedCandidates();
    } else if (type == 'answer') {
      final sdp = data['sdp'];
      await _peerConnection!
          .setRemoteDescription(RTCSessionDescription(sdp, 'answer'));
      await _processQueuedCandidates();
    } else if (type == 'candidate') {
      final candidate = RTCIceCandidate(
        data['candidate'],
        data['sdpMid'],
        data['sdpMLineIndex'],
      );

      final remoteDesc = await _peerConnection!.getRemoteDescription();
      if (remoteDesc == null) {
        _queuedCandidates.add(candidate);
      } else {
        await _peerConnection!.addCandidate(candidate);
      }
    }
  }

  Future<Map<String, dynamic>> createAnswerAndSetLocal() async {
    if (_peerConnection == null) {
      throw Exception('Peer connection not initialized');
    }
    final answer = await _peerConnection!.createAnswer();
    await _peerConnection!.setLocalDescription(answer);
    return {
      'type': 'answer',
      'sdp': answer.sdp,
    };
  }

  Future<bool> sendData(String text) async {
    if (_dataChannel == null ||
        _dataChannel!.state != RTCDataChannelState.RTCDataChannelOpen) {
      return false;
    }

    await _dataChannel!.send(RTCDataChannelMessage(text));
    return true;
  }

  Future<void> close() async {
    AppLogger.debug('Closing WebRTC peer connection');
    _queuedCandidates.clear();
    await _dataChannel?.close();
    _dataChannel = null;

    await _peerConnection?.close();
    _peerConnection = null;
  }

  void dispose() {
    _connectionStateController.close();
    _messageController.close();
    _channelStateController.close();
  }
}
