import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/encline_tokens.dart';
import '../widgets/ui/encline_buttons.dart';
import '../widgets/ui/encline_chip.dart';
import '../widgets/ui/encline_sheet.dart';
import 'app_config.dart';
import 'app_logger.dart';

class ReleaseManifest {
  final String versionName;
  final int versionCode;
  final int minSupportedVersionCode;
  final String apkUrl;
  final String sha256;
  final String notes;

  const ReleaseManifest({
    required this.versionName,
    required this.versionCode,
    required this.minSupportedVersionCode,
    required this.apkUrl,
    required this.sha256,
    required this.notes,
  });

  factory ReleaseManifest.fromJson(Map<String, dynamic> map) {
    final versionName = (map['versionName'] ?? '').toString().trim();
    final versionCode = (map['versionCode'] as num?)?.toInt() ?? 0;
    final minSupported = (map['minSupportedVersionCode'] as num?)?.toInt() ?? 0;
    final apkUrl = (map['apkUrl'] ?? '').toString().trim();
    final sha = (map['sha256'] ?? '').toString().trim().toLowerCase();
    final notes = (map['notes'] ?? '').toString().trim();

    if (versionName.isEmpty || versionCode <= 0 || apkUrl.isEmpty) {
      throw const FormatException('Incomplete release manifest');
    }

    return ReleaseManifest(
      versionName: versionName,
      versionCode: versionCode,
      minSupportedVersionCode: minSupported,
      apkUrl: apkUrl,
      sha256: sha,
      notes: notes,
    );
  }
}

class UpdateService {
  static const MethodChannel _channel = MethodChannel('com.encline.app/updater');
  static const String _lastCheckKey = 'encline_last_update_check_ms';
  static const Duration checkInterval = Duration(hours: 6);

  static bool isUpdateAvailable({
    required int currentVersionCode,
    required ReleaseManifest manifest,
  }) =>
      manifest.versionCode > currentVersionCode;

  static bool isUpdateMandatory({
    required int currentVersionCode,
    required ReleaseManifest manifest,
  }) =>
      currentVersionCode < manifest.minSupportedVersionCode;

  static bool verifySha256(List<int> bytes, String expectedHex) {
    if (expectedHex.trim().isEmpty) return false;
    final digest = sha256.convert(bytes).toString().toLowerCase();
    return digest == expectedHex.trim().toLowerCase();
  }

  static Future<bool> isCheckDue({
    DateTime? now,
    bool force = false,
  }) async {
    if (force) return true;
    final prefs = await SharedPreferences.getInstance();
    final lastMs = prefs.getInt(_lastCheckKey);
    if (lastMs == null) return true;
    final current = now ?? DateTime.now();
    return current.millisecondsSinceEpoch - lastMs >=
        checkInterval.inMilliseconds;
  }

  static Future<void> markChecked([DateTime? now]) async {
    final prefs = await SharedPreferences.getInstance();
    final current = now ?? DateTime.now();
    await prefs.setInt(_lastCheckKey, current.millisecondsSinceEpoch);
  }

  static Future<void> checkForUpdates(
    BuildContext context, {
    bool force = false,
    http.Client? client,
  }) async {
    if (kIsWeb) {
      if (force && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Web app updates automatically when reloaded.'),
          ),
        );
      }
      return;
    }

    Uri? manifestUri;
    try {
      manifestUri = AppConfig.resolveUpdateManifestUri();
    } catch (_) {
      manifestUri = null;
    }

    if (manifestUri == null) {
      if (force && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Update feed is not configured for this build.'),
          ),
        );
      }
      return;
    }

    final due = await isCheckDue(force: force);
    if (!due) return;

    final httpClient = client ?? http.Client();
    try {
      final info = await PackageInfo.fromPlatform();
      final currentCode = int.tryParse(info.buildNumber) ?? 0;

      final response = await httpClient
          .get(manifestUri)
          .timeout(const Duration(seconds: 10));
      await markChecked();

      if (response.statusCode != 200) {
        if (force && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not reach update manifest.')),
          );
        }
        return;
      }

      final decoded = json.decode(response.body) as Map<String, dynamic>;
      final manifest = ReleaseManifest.fromJson(decoded);
      final mandatory = isUpdateMandatory(
        currentVersionCode: currentCode,
        manifest: manifest,
      );
      final available = isUpdateAvailable(
        currentVersionCode: currentCode,
        manifest: manifest,
      );

      if (!available && !mandatory) {
        if (force && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You are up to date (${info.version} build ${info.buildNumber}).',
              ),
            ),
          );
        }
        return;
      }

      if (!context.mounted) return;
      await showUpdateSheet(
        context: context,
        manifest: manifest,
        mandatory: mandatory,
        client: httpClient,
      );
    } catch (e) {
      AppLogger.warn('Update check failed (${e.runtimeType})');
      if (force && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to check for updates right now.')),
        );
      }
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  static Future<void> showUpdateSheet({
    required BuildContext context,
    required ReleaseManifest manifest,
    required bool mandatory,
    http.Client? client,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: !mandatory,
      enableDrag: !mandatory,
      builder: (ctx) => PopScope(
        canPop: !mandatory,
        child: _UpdateSheetContent(
          manifest: manifest,
          mandatory: mandatory,
          client: client,
        ),
      ),
    );
  }

  static Future<bool> launchAndroidInstaller(String apkPath) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'installApk',
        {'path': apkPath},
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }
}

class _UpdateSheetContent extends StatefulWidget {
  final ReleaseManifest manifest;
  final bool mandatory;
  final http.Client? client;

  const _UpdateSheetContent({
    required this.manifest,
    required this.mandatory,
    this.client,
  });

  @override
  State<_UpdateSheetContent> createState() => _UpdateSheetContentState();
}

class _UpdateSheetContentState extends State<_UpdateSheetContent> {
  final ValueNotifier<double?> _progress = ValueNotifier<double?>(null);
  bool _downloading = false;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Future<void> _downloadAndInstall() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _errorMessage = null;
      _statusMessage = 'Downloading release package...';
    });
    _progress.value = 0;

    final ownClient = widget.client == null;
    final client = widget.client ?? http.Client();
    try {
      final uri = Uri.parse(widget.manifest.apkUrl);
      if (uri.scheme.toLowerCase() != 'https') {
        throw StateError('APK download requires HTTPS.');
      }

      final request = http.Request('GET', uri);
      final streamed =
          await client.send(request).timeout(const Duration(seconds: 30));
      if (streamed.statusCode != 200) {
        throw StateError('Download failed (${streamed.statusCode}).');
      }

      final total = streamed.contentLength ?? 0;
      final bytes = <int>[];
      var received = 0;

      await for (final chunk in streamed.stream) {
        bytes.addAll(chunk);
        received += chunk.length;
        if (total > 0) {
          _progress.value = (received / total).clamp(0.0, 1.0);
        } else {
          _progress.value = null;
        }
      }

      if (mounted) {
        setState(() => _statusMessage = 'Verifying SHA-256 checksum...');
      }

      if (!UpdateService.verifySha256(bytes, widget.manifest.sha256)) {
        throw StateError('SHA-256 verification failed.');
      }

      final tempDir = await getTemporaryDirectory();
      final updatesDir = Directory('${tempDir.path}/updates');
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      }
      final apkFile = File('${updatesDir.path}/encline-update.apk');
      await apkFile.writeAsBytes(bytes, flush: true);

      if (mounted) {
        setState(() => _statusMessage = 'Opening Android installer...');
      }

      final started = await UpdateService.launchAndroidInstaller(apkFile.path);
      if (!started) {
        final fallbackOk = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!fallbackOk) {
          throw StateError('Unable to launch system installer or browser.');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Bad state: ', '');
        });
      }
    } finally {
      if (ownClient) {
        client.close();
      }
      if (mounted) {
        setState(() => _downloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return EnclineSheetScaffold(
      title: widget.mandatory ? 'Update Required' : 'Update Available',
      trailing: widget.mandatory
          ? null
          : IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Close',
              onPressed: _downloading ? null : () => Navigator.of(context).pop(),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: tokens.spaceSm,
            runSpacing: tokens.spaceXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              EnclineStatusBadge(
                label:
                    'v${widget.manifest.versionName} (${widget.manifest.versionCode})',
                icon: Icons.new_releases_outlined,
                tone: widget.mandatory
                    ? EnclineBadgeTone.mismatch
                    : EnclineBadgeTone.verified,
              ),
              if (widget.mandatory)
                const EnclineStatusBadge(
                  label: 'Required security release',
                  icon: Icons.warning_amber_rounded,
                  tone: EnclineBadgeTone.mismatch,
                ),
            ],
          ),
          SizedBox(height: tokens.spaceMd),
          Text(
            widget.manifest.notes.isNotEmpty
                ? widget.manifest.notes
                : 'A signed update for Encline is ready to install.',
            style: tokens.bodyStyle(color: tokens.text2),
          ),
          if (_downloading) ...[
            SizedBox(height: tokens.spaceLg),
            if (_statusMessage != null)
              Text(_statusMessage!, style: tokens.captionStyle()),
            SizedBox(height: tokens.spaceSm),
            ValueListenableBuilder<double?>(
              valueListenable: _progress,
              builder: (context, val, _) {
                return LinearProgressIndicator(
                  value: val,
                  minHeight: 6,
                  backgroundColor: tokens.surface2,
                );
              },
            ),
          ],
          if (_errorMessage != null) ...[
            SizedBox(height: tokens.spaceMd),
            Text(
              _errorMessage!,
              style: tokens.captionStyle(color: tokens.keyMismatch),
            ),
          ],
          SizedBox(height: tokens.spaceLg),
          EnclinePrimaryButton(
            label: _downloading ? 'Updating...' : 'Update',
            icon: Icons.download_outlined,
            isLoading: _downloading,
            onPressed: _downloading ? null : _downloadAndInstall,
          ),
          if (!widget.mandatory && !_downloading) ...[
            SizedBox(height: tokens.spaceSm),
            EnclineSecondaryButton(
              label: 'Later',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }
}
