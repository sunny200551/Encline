import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'encryption_service.dart';

class SafetyNumber {
  static final Sha256 _sha256 = Sha256();

  /// Computes a deterministic 60-digit safety number (12 groups of 5 digits)
  /// from two Ed25519 public keys, independent of peer ordering.
  static Future<String> computeNumericCode(
    String myEd25519Hex,
    String peerEd25519Hex,
  ) async {
    final digest = await computePairDigestHex(myEd25519Hex, peerEd25519Hex);
    final bytes = EncryptionService.hexToBytes(digest);
    final buffer = StringBuffer();
    for (var i = 0; i < 12; i++) {
      final b0 = bytes[(i * 2) % bytes.length];
      final b1 = bytes[(i * 2 + 1) % bytes.length];
      final b2 = bytes[(i * 2 + 2) % bytes.length];
      final value = ((b0 << 16) | (b1 << 8) | b2) % 100000;
      if (i > 0) {
        buffer.write(i % 4 == 0 ? '\n' : ' ');
      }
      buffer.write(value.toString().padLeft(5, '0'));
    }
    return buffer.toString();
  }

  /// Computes a symmetric SHA-256 hex digest over sorted identity keys.
  static Future<String> computePairDigestHex(
    String keyAHex,
    String keyBHex,
  ) async {
    final a = keyAHex.trim().toLowerCase();
    final b = keyBHex.trim().toLowerCase();
    final sorted = a.compareTo(b) <= 0 ? '$a:$b' : '$b:$a';
    final hash = await _sha256.hash(utf8.encode(sorted));
    return EncryptionService.bytesToHex(hash.bytes);
  }

  /// Builds the QR verification payload for out-of-band comparison.
  static Future<String> buildQrPayload(
    String myEd25519Hex,
    String peerEd25519Hex,
  ) async {
    final digest = await computePairDigestHex(myEd25519Hex, peerEd25519Hex);
    return 'encline-verify:$digest';
  }

  /// Validates whether a scanned QR string matches the current peer pairing.
  static Future<bool> verifyQrPayload(
    String scannedPayload,
    String myEd25519Hex,
    String peerEd25519Hex,
  ) async {
    final expected = await buildQrPayload(myEd25519Hex, peerEd25519Hex);
    return scannedPayload.trim().toLowerCase() == expected.toLowerCase();
  }

  /// Formats a hex public key into grouped 4-character blocks for visual inspection.
  static String formatFingerprint(String hex, {int maxGroups = 16}) {
    final clean = hex.trim().toUpperCase();
    if (clean.isEmpty) return 'Unavailable';
    final groups = <String>[];
    for (var i = 0; i < clean.length && groups.length < maxGroups; i += 4) {
      final end = (i + 4 <= clean.length) ? i + 4 : clean.length;
      groups.add(clean.substring(i, end));
    }
    return groups.join(' ');
  }

  /// Short readable fingerprint preview (first 8 and last 8 characters).
  static String shortFingerprint(String hex) {
    final clean = hex.trim().toUpperCase();
    if (clean.length <= 16) return clean;
    return '${clean.substring(0, 8)} · ${clean.substring(clean.length - 8)}';
  }
}
