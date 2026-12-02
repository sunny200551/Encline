import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/core/storage_service.dart';
import 'package:frontend/models/message.dart';
import 'package:frontend/models/room.dart';
import 'package:frontend/models/trusted_contact.dart';

class MockPathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async {
    return Directory.systemTemp.path;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('StorageService Tests', () {
    late StorageService storageService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      PathProviderPlatform.instance = MockPathProviderPlatform();
      storageService = StorageService(secureStore: InMemoryKeyStore());
    });

    test('Onboarding and Theme Settings Store/Retrieve', () async {
      expect(await storageService.isOnboardingComplete(), isFalse);
      await storageService.setOnboardingComplete(true);
      expect(await storageService.isOnboardingComplete(), isTrue);

      expect(await storageService.isDarkMode(), isTrue);
      await storageService.setDarkMode(false);
      expect(await storageService.isDarkMode(), isFalse);

      expect(await storageService.getAccentName(), equals('cobalt'));
      await storageService.setAccentName('teal');
      expect(await storageService.getAccentName(), equals('teal'));
    });

    test('Room Storage Lifecycle and Secret Stripping', () async {
      final now = DateTime.now();
      final room1 = Room(
        id: 'ROOM11',
        expirationTime: now.add(const Duration(minutes: 5)),
        messageExpirationMinutes: 10,
        isHost: true,
        myX25519PublicKeyHex: 'aabbcc',
        myEd25519PublicKeyHex: 'ddeeff',
        myX25519PrivateKeyHex: 'secret-x-priv',
        myEd25519PrivateKeyHex: 'secret-ed-priv',
        symmetricKey: Uint8List.fromList(List.filled(32, 7)),
      );

      final roomExpired = Room(
        id: 'ROOMEX',
        expirationTime: now.subtract(const Duration(minutes: 5)),
        messageExpirationMinutes: 10,
        isHost: false,
        myX25519PublicKeyHex: '112233',
        myEd25519PublicKeyHex: '445566',
      );

      await storageService.saveRoom(room1);
      await storageService.saveRoom(roomExpired);

      // Verify private keys are NOT written into SharedPreferences JSON
      final prefs = await SharedPreferences.getInstance();
      final rawRooms = prefs.getStringList('encline_recent_rooms') ?? [];
      expect(rawRooms.join(), isNot(contains('secret-x-priv')));
      expect(rawRooms.join(), isNot(contains('secret-ed-priv')));
      expect(rawRooms.join(), isNot(contains('symmetricKeyHex')));

      // Hydrated room should still reconstruct secrets from secure store
      final recent = await storageService.getRecentRooms();
      expect(recent.length, equals(1));
      expect(recent.first.id, equals('ROOM11'));
      expect(recent.first.myX25519PrivateKeyHex, equals('secret-x-priv'));
      expect(recent.first.symmetricKey, isNotNull);
    });

    test('Identity Keys and Trusted Passcodes stay out of SharedPreferences',
        () async {
      await storageService.saveMyEd25519Keys('priv-hex-123', 'pub-hex-456');
      final contact = TrustedContact(
        nickname: 'Alice',
        x25519PublicKeyHex: 'x-pub',
        ed25519PublicKeyHex: 'ed-pub',
        addedAt: DateTime.now(),
        reconnectPasscode: 'PASS999',
      );
      await storageService.saveTrustedContact(contact);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('encline_my_ed25519_private_key'), isNull);
      final contactsRaw = prefs.getStringList('encline_trusted_contacts') ?? [];
      expect(contactsRaw.join(), isNot(contains('PASS999')));

      expect(
        await storageService.getMyEd25519PrivateKeyHex(),
        equals('priv-hex-123'),
      );
      final contacts = await storageService.getTrustedContacts();
      expect(contacts.single.reconnectPasscode, equals('PASS999'));

      await storageService.wipeAllData();
      expect(await storageService.getMyEd25519PrivateKeyHex(), isNull);
      expect(await storageService.getTrustedContacts(), isEmpty);
    });

    test('Message Log and Shredding', () async {
      const roomId = 'TESTSH';
      final msg1 = Message(
        id: 'msg1',
        roomId: roomId,
        senderId: 'me',
        text: 'Hello target message',
        timestamp: DateTime.now(),
      );

      final msg2 = Message(
        id: 'msg2',
        roomId: roomId,
        senderId: 'peer',
        text: 'Reply target message',
        timestamp: DateTime.now(),
        isSystem: false,
      );

      await storageService.saveMessage(msg1);
      await storageService.saveMessage(msg2);

      final list = await storageService.getMessages(roomId);
      expect(list.length, equals(2));
      expect(list[0].text, equals('Hello target message'));
      expect(list[1].text, equals('Reply target message'));

      await storageService.deleteRoomData(roomId);

      final listAfterShred = await storageService.getMessages(roomId);
      expect(listAfterShred.length, equals(0));
    });
  });
}
