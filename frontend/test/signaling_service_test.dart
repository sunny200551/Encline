import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/signaling_service.dart';

void main() {
  group('SignalingService connection reuse', () {
    test('connect() reuses existing socket until disconnect() resets it', () {
      final signaling = SignalingService();
      addTearDown(() {
        signaling.disconnect();
        signaling.dispose();
      });

      signaling.connect();
      final firstSocket = signaling.debugSocket;
      expect(firstSocket, isNotNull);

      signaling.connect();
      signaling.connect();
      signaling.connect();
      expect(identical(signaling.debugSocket, firstSocket), isTrue);

      signaling.disconnect();
      expect(signaling.debugSocket, isNull);
      expect(signaling.isConnected, isFalse);

      signaling.connect();
      expect(signaling.debugSocket, isNotNull);
    });
  });
}
