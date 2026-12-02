import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/app_config.dart';
import 'package:frontend/core/navigation_state.dart';
import 'package:frontend/core/safety_number.dart';

void main() {
  group('AppConfig security enforcement', () {
    test('rejects empty or plaintext URLs in release native builds', () {
      expect(
        () => AppConfig.resolveSignalingUrl(
          overrideUrl: '',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        throwsStateError,
      );

      expect(
        () => AppConfig.resolveSignalingUrl(
          overrideUrl: 'http://relay.example.com',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        throwsStateError,
      );

      expect(
        () => AppConfig.resolveSignalingUrl(
          overrideUrl: 'ws://relay.example.com',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        throwsStateError,
      );

      expect(
        () => AppConfig.resolveSignalingUrl(
          overrideUrl: 'relay.example.com',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        throwsStateError,
      );
    });

    test('accepts https/wss in release builds and relative path on web', () {
      expect(
        AppConfig.resolveSignalingUrl(
          overrideUrl: 'https://relay.example.com/',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        equals('https://relay.example.com'),
      );

      expect(
        AppConfig.resolveSignalingUrl(
          overrideUrl: 'wss://relay.example.com',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        equals('wss://relay.example.com'),
      );

      final webTarget = AppConfig.resolveSocketTarget(
        overrideUrl: '/realtime',
        releaseModeOverride: true,
        isWebOverride: true,
        webBaseOriginOverride: 'https://encline.vercel.app',
      );
      expect(webTarget.origin, equals('https://encline.vercel.app'));
      expect(webTarget.path, equals('/realtime'));
    });

    test('allows http fallback in debug builds only', () {
      expect(
        AppConfig.resolveSignalingUrl(
          overrideUrl: '10.0.2.2:3000',
          releaseModeOverride: false,
          isWebOverride: false,
        ),
        equals('http://10.0.2.2:3000'),
      );
    });
  });

  group('Invite link parsing security', () {
    test('extracts only room ID and ignores server parameters', () {
      expect(AppNavigationState.extractRoomId('abc234'), equals('ABC234'));
      expect(
        AppNavigationState.extractRoomId(
          'https://encline.example/#/join?room=xyz789&server=http://evil.attacker',
        ),
        equals('XYZ789'),
      );
      expect(
        AppNavigationState.extractRoomId('encline://join?room=COOLCHATS1'),
        equals('COOLCHATS1'),
      );
      expect(
        AppNavigationState.extractRoomId('https://encline.example/#/join'),
        isNull,
      );
    });
  });

  group('SafetyNumber verification', () {
    test('produces identical safety number regardless of peer order', () async {
      final keyA = 'a'.repeat(64);
      final keyB = 'b'.repeat(64);

      final digits1 = await SafetyNumber.computeNumericCode(keyA, keyB);
      final digits2 = await SafetyNumber.computeNumericCode(keyB, keyA);
      expect(digits1, equals(digits2));

      final qr = await SafetyNumber.buildQrPayload(keyA, keyB);
      expect(await SafetyNumber.verifyQrPayload(qr, keyB, keyA), isTrue);
      expect(
        await SafetyNumber.verifyQrPayload(qr, keyA, 'c'.repeat(64)),
        isFalse,
      );
    });
  });
}

extension _RepeatString on String {
  String repeat(int count) => List.filled(count, this).join();
}
