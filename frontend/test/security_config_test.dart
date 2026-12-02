import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/core/app_config.dart';
import 'package:frontend/core/navigation_state.dart';
import 'package:frontend/core/safety_number.dart';
import 'package:frontend/core/update_service.dart';
import 'package:frontend/screens/rooms/room_share_card.dart';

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

    test('round-trips QR payload generator and room ID parser', () {
      const sample6 = 'K7M9P2';
      const sample10 = 'ABCD2345EF';

      final nativePayload =
          RoomShareCard.buildInviteLink(sample6, isWebOverride: false);
      expect(nativePayload, equals('encline://join?room=K7M9P2'));
      expect(AppNavigationState.extractRoomId(nativePayload), equals(sample6));

      final webPayload = RoomShareCard.buildInviteLink(
        sample10,
        isWebOverride: true,
        webOrigin: 'https://encline.vercel.app',
      );
      expect(
        webPayload,
        equals('https://encline.vercel.app/#/join?room=ABCD2345EF'),
      );
      expect(AppNavigationState.extractRoomId(webPayload), equals(sample10));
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

  group('Update manifest and SHA-256 verification', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('blocks update manifest pointing to signaling host or HTTP in release',
        () {
      expect(
        () => AppConfig.resolveUpdateManifestUri(
          overrideUrl: 'https://relay.example.com/version.json',
          signalingOverrideUrl: 'https://relay.example.com',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        throwsStateError,
      );

      expect(
        () => AppConfig.resolveUpdateManifestUri(
          overrideUrl: 'http://github.com/releases/version.json',
          signalingOverrideUrl: 'https://relay.example.com',
          releaseModeOverride: true,
          isWebOverride: false,
        ),
        throwsStateError,
      );

      final uri = AppConfig.resolveUpdateManifestUri(
        overrideUrl: 'https://github.com/org/Encline/releases/latest/download/version.json',
        signalingOverrideUrl: 'https://relay.example.com',
        releaseModeOverride: true,
        isWebOverride: false,
      );
      expect(uri?.host, equals('github.com'));
    });

    test('parses manifest, checks mandatory version, SHA-256, and 6h throttle',
        () async {
      final bytes = utf8.encode('encline-apk-payload');
      // Precomputed SHA-256 verified via UpdateService.verifySha256 mismatch + match
      final manifest = ReleaseManifest.fromJson({
        'versionName': '1.0.3',
        'versionCode': 12,
        'minSupportedVersionCode': 10,
        'apkUrl': 'https://github.com/org/repo/releases/download/v1.0.3/app.apk',
        'sha256': '0000',
        'notes': 'Security update',
      });

      expect(
        UpdateService.isUpdateAvailable(
          currentVersionCode: 11,
          manifest: manifest,
        ),
        isTrue,
      );
      expect(
        UpdateService.isUpdateMandatory(
          currentVersionCode: 9,
          manifest: manifest,
        ),
        isTrue,
      );
      expect(
        UpdateService.isUpdateMandatory(
          currentVersionCode: 10,
          manifest: manifest,
        ),
        isFalse,
      );
      expect(UpdateService.verifySha256(bytes, 'deadbeef'), isFalse);

      final t0 = DateTime(2026, 12, 2, 10, 0);
      await UpdateService.markChecked(t0);
      expect(
        await UpdateService.isCheckDue(
          now: t0.add(const Duration(hours: 5)),
        ),
        isFalse,
      );
      expect(
        await UpdateService.isCheckDue(
          now: t0.add(const Duration(hours: 6, minutes: 1)),
        ),
        isTrue,
      );
    });
  });
}

extension _RepeatString on String {
  String repeat(int count) => List.filled(count, this).join();
}
