import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

class SocketTarget {
  final String origin;
  final String? path;

  const SocketTarget({required this.origin, this.path});
}

class AppConfig {
  static const String _envSignalingUrl = String.fromEnvironment('SIGNALING_URL');
  static const String _envUpdateManifestUrl = String.fromEnvironment(
    'UPDATE_MANIFEST_URL',
  );

  /// Resolves and validates the compile-time signaling endpoint.
  ///
  /// Release builds enforce `https://` or `wss://` (or a same-origin relative
  /// path starting with `/` on web). Plaintext `http://` fallback is permitted
  /// in debug builds only.
  static String resolveSignalingUrl({
    String? overrideUrl,
    bool? releaseModeOverride,
    bool? isWebOverride,
  }) {
    final isRelease = releaseModeOverride ?? kReleaseMode;
    final isWeb = isWebOverride ?? kIsWeb;
    var url = (overrideUrl ?? _envSignalingUrl).trim();

    if (url.isEmpty) {
      if (isWeb && isRelease) {
        return '/realtime';
      }
      if (isRelease) {
        throw StateError(
          'SIGNALING_URL is not configured. Build with --dart-define-from-file=env/app.env.json.',
        );
      }
      return 'http://localhost:3000';
    }

    if (isWeb && url.startsWith('/')) {
      return url;
    }

    final hasScheme = url.contains('://');
    if (!hasScheme) {
      if (isRelease) {
        throw StateError(
          'Insecure endpoint configuration: release builds require an https:// or wss:// URL.',
        );
      }
      url = 'http://$url';
    }

    final parsed = Uri.tryParse(url);
    if (parsed == null || parsed.host.isEmpty) {
      throw StateError('Invalid SIGNALING_URL configuration.');
    }

    final scheme = parsed.scheme.toLowerCase();
    if (isRelease) {
      if (scheme != 'https' && scheme != 'wss') {
        throw StateError(
          'Insecure transport ($scheme) is blocked in release builds. Use https:// or wss://.',
        );
      }
    } else {
      if (scheme != 'https' && scheme != 'wss' && scheme != 'http' && scheme != 'ws') {
        throw StateError('Unsupported URL scheme: $scheme');
      }
    }

    return parsed.toString().replaceFirst(RegExp(r'/+$'), '');
  }

  /// Converts the configured URL into a Socket.IO origin and optional custom path.
  static SocketTarget resolveSocketTarget({
    String? overrideUrl,
    bool? releaseModeOverride,
    bool? isWebOverride,
    String? webBaseOriginOverride,
  }) {
    final isWeb = isWebOverride ?? kIsWeb;
    final resolved = resolveSignalingUrl(
      overrideUrl: overrideUrl,
      releaseModeOverride: releaseModeOverride,
      isWebOverride: isWeb,
    );

    if (isWeb && resolved.startsWith('/')) {
      final origin = webBaseOriginOverride ?? Uri.base.origin;
      return SocketTarget(origin: origin, path: resolved);
    }

    return SocketTarget(origin: resolved);
  }

  /// Resolves an HTTP(S) `/health` endpoint for optional pre-warming, or null
  /// when running behind a relative same-origin proxy path.
  static Uri? resolveHealthUri({
    String? overrideUrl,
    bool? releaseModeOverride,
    bool? isWebOverride,
  }) {
    final resolved = resolveSignalingUrl(
      overrideUrl: overrideUrl,
      releaseModeOverride: releaseModeOverride,
      isWebOverride: isWebOverride,
    );
    if (resolved.startsWith('/')) {
      return null;
    }
    final parsed = Uri.parse(resolved);
    final httpScheme = parsed.scheme == 'wss'
        ? 'https'
        : (parsed.scheme == 'ws' ? 'http' : parsed.scheme);
    return parsed.replace(scheme: httpScheme, path: '/health', query: null, fragment: null);
  }

  /// Resolves the compile-time update manifest URL (`UPDATE_MANIFEST_URL`).
  ///
  /// Never hardcoded; release builds require `https://`, and the host must not
  /// match the configured signaling server.
  static Uri? resolveUpdateManifestUri({
    String? overrideUrl,
    String? signalingOverrideUrl,
    bool? releaseModeOverride,
    bool? isWebOverride,
  }) {
    final isRelease = releaseModeOverride ?? kReleaseMode;
    final isWeb = isWebOverride ?? kIsWeb;
    final raw = (overrideUrl ?? _envUpdateManifestUrl).trim();
    if (raw.isEmpty) return null;

    final parsed = Uri.tryParse(raw);
    if (parsed == null || parsed.host.isEmpty) {
      throw StateError('Invalid UPDATE_MANIFEST_URL configuration.');
    }

    final scheme = parsed.scheme.toLowerCase();
    if (isRelease && scheme != 'https') {
      throw StateError(
        'UPDATE_MANIFEST_URL must use https:// in release builds.',
      );
    }
    if (scheme != 'https' && scheme != 'http') {
      throw StateError('Unsupported UPDATE_MANIFEST_URL scheme: $scheme');
    }

    try {
      final sig = resolveSignalingUrl(
        overrideUrl: signalingOverrideUrl,
        releaseModeOverride: releaseModeOverride,
        isWebOverride: isWeb,
      );
      if (!sig.startsWith('/')) {
        final sigUri = Uri.tryParse(sig);
        if (sigUri != null &&
            sigUri.host.isNotEmpty &&
            sigUri.host.toLowerCase() == parsed.host.toLowerCase()) {
          throw StateError(
            'UPDATE_MANIFEST_URL must not point to the signaling server.',
          );
        }
      }
    } on StateError {
      rethrow;
    } catch (_) {}

    return parsed;
  }
}
