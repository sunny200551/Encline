import 'dart:convert';
import 'dart:io' show Directory, File, FileSystemEntity;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/message.dart';
import '../models/room.dart';
import '../models/trusted_contact.dart';
import 'app_logger.dart';
import 'encryption_service.dart';

abstract class SecureKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
}

/// Hardware-backed / encrypted keystore on native platforms.
class FlutterSecureKeyStore implements SecureKeyStore {
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// Volatile in-memory keystore used on Web (so private keys never touch localStorage)
/// and in unit tests.
class InMemoryKeyStore implements SecureKeyStore {
  final Map<String, String> _memory = {};

  @override
  Future<String?> read(String key) async => _memory[key];

  @override
  Future<void> write(String key, String value) async {
    _memory[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _memory.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _memory.clear();
  }
}

class StorageService {
  static const String _roomsKey = 'encline_recent_rooms';
  static const String _onboardingCompleteKey = 'encline_onboarding_complete';
  static const String _themeModeKey = 'encline_theme_mode';
  static const String _accentKey = 'encline_theme_accent';
  static const String _contactsKey = 'encline_trusted_contacts';
  static const String _legacyPrivateKeyPref = 'encline_my_ed25519_private_key';
  static const String _legacyPublicKeyPref = 'encline_my_ed25519_public_key';
  static const String _myPrivateKeyKey = 'encline_secure_ed25519_private_key';
  static const String _myPublicKeyKey = 'encline_secure_ed25519_public_key';
  static const String _deviceIdKey = 'encline_device_id';

  static final InMemoryKeyStore _webSessionKeyStore = InMemoryKeyStore();

  final SecureKeyStore _secureStore;

  StorageService({SecureKeyStore? secureStore})
      : _secureStore = secureStore ??
            (kIsWeb ? _webSessionKeyStore : FlutterSecureKeyStore());

  bool get usesPersistentSecureStorage => !kIsWeb;

  Future<Directory> get _localDirectory async {
    if (kIsWeb) {
      throw UnsupportedError('File system access not supported on Web');
    }
    return await getApplicationDocumentsDirectory();
  }

  Future<File> _getMessagesFile(String roomId) async {
    if (kIsWeb) {
      throw UnsupportedError('File system access not supported on Web');
    }
    final dir = await _localDirectory;
    return File('${dir.path}/messages_$roomId.json');
  }

  // 1. UI Preferences (non-sensitive)

  Future<bool> isOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingCompleteKey) ?? false;
  }

  Future<void> setOnboardingComplete(bool complete) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingCompleteKey, complete);
  }

  Future<bool> isDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_themeModeKey) ?? true;
  }

  Future<void> setDarkMode(bool dark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeModeKey, dark);
  }

  Future<String> getAccentName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_accentKey) ?? 'cobalt';
  }

  Future<void> setAccentName(String accentName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accentKey, accentName);
  }

  // 2. Identity Key & Device ID Storage
  // Native: stored in OS Keystore / EncryptedSharedPreferences via SecureKeyStore.
  // Web: kept strictly in volatile memory via InMemoryKeyStore.

  Future<String?> getMyEd25519PrivateKeyHex() async {
    final secureVal = await _secureStore.read(_myPrivateKeyKey);
    if (secureVal != null && secureVal.isNotEmpty) {
      return secureVal;
    }

    // Purge any legacy plaintext identity keys from SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final legacyPriv = prefs.getString(_legacyPrivateKeyPref);
    final legacyPub = prefs.getString(_legacyPublicKeyPref);
    if (legacyPriv != null && legacyPriv.isNotEmpty) {
      if (!kIsWeb && legacyPub != null && legacyPub.isNotEmpty) {
        await _secureStore.write(_myPrivateKeyKey, legacyPriv);
        await _secureStore.write(_myPublicKeyKey, legacyPub);
      }
      await prefs.remove(_legacyPrivateKeyPref);
      await prefs.remove(_legacyPublicKeyPref);
      if (!kIsWeb) {
        return legacyPriv;
      }
    }
    return null;
  }

  Future<String?> getMyEd25519PublicKeyHex() async {
    final secureVal = await _secureStore.read(_myPublicKeyKey);
    if (secureVal != null && secureVal.isNotEmpty) {
      return secureVal;
    }
    return null;
  }

  Future<void> saveMyEd25519Keys(String privateHex, String publicHex) async {
    await _secureStore.write(_myPrivateKeyKey, privateHex);
    await _secureStore.write(_myPublicKeyKey, publicHex);

    // Ensure legacy plaintext SharedPreferences entries are never retained
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyPrivateKeyPref);
    await prefs.remove(_legacyPublicKeyPref);
  }

  Future<String> getOrCreateDeviceId() async {
    var deviceId = await _secureStore.read(_deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final legacyId = prefs.getString(_deviceIdKey);
      if (legacyId != null && legacyId.isNotEmpty && !kIsWeb) {
        deviceId = legacyId;
        await prefs.remove(_deviceIdKey);
      } else {
        deviceId = const Uuid().v4();
      }
      await _secureStore.write(_deviceIdKey, deviceId);
    }
    return deviceId;
  }

  // 3. Trusted Contacts Management

  Future<List<TrustedContact>> getTrustedContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_contactsKey) ?? [];
    final contacts = <TrustedContact>[];
    var scrubbedLegacy = false;

    for (final item in list) {
      try {
        final decoded = json.decode(item) as Map<String, dynamic>;
        var contact = TrustedContact.fromMap(decoded);

        // Migrate any legacy plaintext reconnectPasscode out of SharedPreferences
        if (decoded.containsKey('reconnectPasscode') &&
            decoded['reconnectPasscode'] != null) {
          scrubbedLegacy = true;
          final legacyCode = decoded['reconnectPasscode'].toString();
          if (!kIsWeb && legacyCode.isNotEmpty) {
            await _secureStore.write(
              _passcodeStoreKey(contact.ed25519PublicKeyHex),
              legacyCode,
            );
          }
        }

        final storedCode = await _secureStore.read(
          _passcodeStoreKey(contact.ed25519PublicKeyHex),
        );
        if (storedCode != null && storedCode.isNotEmpty) {
          contact = contact.copyWith(reconnectPasscode: storedCode);
        }
        contacts.add(contact);
      } catch (_) {
        scrubbedLegacy = true;
      }
    }

    if (scrubbedLegacy) {
      await prefs.setStringList(
        _contactsKey,
        contacts.map((c) => c.toJson()).toList(),
      );
    }

    return contacts;
  }

  Future<void> saveTrustedContact(TrustedContact contact) async {
    final contacts = await getTrustedContacts();
    contacts.removeWhere(
      (c) => c.ed25519PublicKeyHex == contact.ed25519PublicKeyHex,
    );
    contacts.insert(0, contact);
    if (contact.reconnectPasscode != null &&
        contact.reconnectPasscode!.isNotEmpty) {
      await _secureStore.write(
        _passcodeStoreKey(contact.ed25519PublicKeyHex),
        contact.reconnectPasscode!,
      );
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _contactsKey,
      contacts.map((c) => c.toJson()).toList(),
    );
  }

  Future<void> updateContactPasscode(
    String ed25519PublicKeyHex,
    String passcode,
  ) async {
    await _secureStore.write(
      _passcodeStoreKey(ed25519PublicKeyHex),
      passcode,
    );
  }

  Future<void> removeTrustedContact(String ed25519KeyHex) async {
    final contacts = await getTrustedContacts();
    contacts.removeWhere((c) => c.ed25519PublicKeyHex == ed25519KeyHex);
    await _secureStore.delete(_passcodeStoreKey(ed25519KeyHex));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _contactsKey,
      contacts.map((c) => c.toJson()).toList(),
    );
  }

  String _passcodeStoreKey(String ed25519PublicKeyHex) =>
      'encline_contact_passcode_$ed25519PublicKeyHex';

  // 4. Room management (secret keys are kept out of SharedPreferences)

  String _roomSecretStoreKey(String roomId) => 'encline_room_secret_$roomId';

  Future<void> saveRoom(Room room) async {
    final rooms = await getRecentRooms();
    final index = rooms.indexWhere((r) => r.id == room.id);
    if (index != -1) {
      rooms[index] = room;
    } else {
      rooms.insert(0, room);
    }
    await _saveRoomsList(rooms);

    // Save ephemeral room secrets in SecureKeyStore (memory-only on web)
    final secretMap = <String, String?>{
      'myX25519PrivateKeyHex': room.myX25519PrivateKeyHex,
      'myEd25519PrivateKeyHex': room.myEd25519PrivateKeyHex,
      'symmetricKeyHex': room.symmetricKey != null
          ? EncryptionService.bytesToHex(room.symmetricKey!)
          : null,
    };
    await _secureStore.write(_roomSecretStoreKey(room.id), json.encode(secretMap));
  }

  Future<List<Room>> getRecentRooms() async {
    final prefs = await SharedPreferences.getInstance();
    final roomsJson = prefs.getStringList(_roomsKey) ?? [];

    final List<Room> rooms = [];
    final now = DateTime.now();
    bool needsWipe = false;

    for (final jsonStr in roomsJson) {
      try {
        final decoded = json.decode(jsonStr) as Map<String, dynamic>;
        final room = Room.fromMap(decoded);

        // Scrub any legacy serialized private keys from SharedPreferences
        if (decoded.containsKey('myX25519PrivateKeyHex') ||
            decoded.containsKey('myEd25519PrivateKeyHex') ||
            decoded.containsKey('symmetricKeyHex')) {
          needsWipe = true;
        }

        if (room.expirationTime.isAfter(now)) {
          await _hydrateRoomSecrets(room);
          rooms.add(room);
        } else {
          needsWipe = true;
          await _secureStore.delete(_roomSecretStoreKey(room.id));
          if (kIsWeb) {
            await prefs.remove('messages_${room.id}');
          } else {
            final file = await _getMessagesFile(room.id);
            await _shredFile(file);
          }
        }
      } catch (_) {
        needsWipe = true;
      }
    }

    if (needsWipe) {
      await _saveRoomsList(rooms);
    }

    return rooms;
  }

  Future<void> _hydrateRoomSecrets(Room room) async {
    try {
      final raw = await _secureStore.read(_roomSecretStoreKey(room.id));
      if (raw == null || raw.isEmpty) return;
      final map = json.decode(raw) as Map<String, dynamic>;
      room.myX25519PrivateKeyHex = map['myX25519PrivateKeyHex'] as String?;
      room.myEd25519PrivateKeyHex = map['myEd25519PrivateKeyHex'] as String?;
      final symHex = map['symmetricKeyHex'] as String?;
      if (symHex != null && symHex.isNotEmpty) {
        room.symmetricKey = EncryptionService.hexToBytes(symHex);
      }
    } catch (e) {
      AppLogger.error('Failed to hydrate room session secrets', e);
    }
  }

  Future<void> _saveRoomsList(List<Room> rooms) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> roomsJson = rooms.map((r) => r.toJson()).toList();
    await prefs.setStringList(_roomsKey, roomsJson);
  }

  Future<void> removeRoomFromRecent(String roomId) async {
    await _secureStore.delete(_roomSecretStoreKey(roomId));
    final prefs = await SharedPreferences.getInstance();
    final roomsJson = prefs.getStringList(_roomsKey) ?? [];
    final List<String> updatedRoomsJson = [];
    for (final jsonStr in roomsJson) {
      try {
        final room = Room.fromJson(jsonStr);
        if (room.id != roomId) {
          updatedRoomsJson.add(jsonStr);
        }
      } catch (_) {}
    }
    await prefs.setStringList(_roomsKey, updatedRoomsJson);
  }

  // 5. Message management

  Future<void> saveMessage(Message message) async {
    final messages = await getMessages(message.roomId);
    messages.add(message);
    await _saveMessages(message.roomId, messages);
  }

  Future<List<Message>> getMessages(String roomId) async {
    if (kIsWeb) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonStr = prefs.getString('messages_$roomId') ?? '';
        if (jsonStr.isEmpty) return [];
        final List<dynamic> list = json.decode(jsonStr);
        return list.map((item) => Message.fromMap(item)).toList();
      } catch (_) {
        return [];
      }
    }

    try {
      final file = await _getMessagesFile(roomId);
      if (!await file.exists()) {
        return [];
      }
      final jsonStr = await file.readAsString();
      if (jsonStr.isEmpty) return [];
      final List<dynamic> list = json.decode(jsonStr);
      return list.map((item) => Message.fromMap(item)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveMessages(String roomId, List<Message> messages) async {
    final jsonStr = json.encode(messages.map((m) => m.toMap()).toList());

    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('messages_$roomId', jsonStr);
      return;
    }

    final file = await _getMessagesFile(roomId);
    await file.writeAsString(jsonStr, flush: true);
  }

  // 6. Secure Shredding and Wipe Utilities

  Future<void> _shredFile(File file) async {
    if (kIsWeb) return;
    if (!await file.exists()) return;

    try {
      final length = await file.length();
      if (length > 0) {
        final zeroBytes = Uint8List(length);
        await file.writeAsBytes(zeroBytes, flush: true);
      }
      await file.delete();
      AppLogger.debug('Shredded and removed local room log file');
    } catch (e) {
      AppLogger.error('Error shredding local file', e);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> deleteRoomData(String roomId) async {
    await _secureStore.delete(_roomSecretStoreKey(roomId));
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('messages_$roomId');
    } else {
      final file = await _getMessagesFile(roomId);
      await _shredFile(file);
    }

    final prefs = await SharedPreferences.getInstance();
    final roomsJson = prefs.getStringList(_roomsKey) ?? [];
    final List<String> updatedRoomsJson = [];
    for (final jsonStr in roomsJson) {
      try {
        final room = Room.fromJson(jsonStr);
        if (room.id != roomId) {
          updatedRoomsJson.add(jsonStr);
        }
      } catch (_) {}
    }
    await prefs.setStringList(_roomsKey, updatedRoomsJson);
  }

  Future<void> wipeAllData() async {
    await _secureStore.deleteAll();

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!kIsWeb) {
      final dir = await _localDirectory;
      if (await dir.exists()) {
        final List<FileSystemEntity> entities = await dir.list().toList();
        for (final entity in entities) {
          if (entity is File &&
              entity.path.contains('messages_') &&
              entity.path.endsWith('.json')) {
            await _shredFile(entity);
          }
        }
      }
    }
  }
}
