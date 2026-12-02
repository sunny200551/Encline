import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/encline_tokens.dart';
import 'storage_service.dart';

class ThemeController extends ChangeNotifier {
  final StorageService _storage;

  Brightness _brightness = Brightness.dark;
  EnclineAccent _accent = EnclineAccent.cobalt;
  bool _isLoaded = false;

  ThemeController({StorageService? storage})
      : _storage = storage ?? StorageService() {
    _loadFuture = _load();
  }

  late final Future<void> _loadFuture;
  Future<void> get initialized => _loadFuture;

  Brightness get brightness => _brightness;
  bool get isDarkMode => _brightness == Brightness.dark;
  EnclineAccent get accent => _accent;
  bool get isLoaded => _isLoaded;

  ThemeData get themeData => AppTheme.build(_brightness, _accent);

  Future<void> _load() async {
    final isDark = await _storage.isDarkMode();
    final accentName = await _storage.getAccentName();
    _brightness = isDark ? Brightness.dark : Brightness.light;
    _accent = EnclineAccent.fromKey(accentName);
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> setDarkMode(bool dark) async {
    final target = dark ? Brightness.dark : Brightness.light;
    if (_brightness == target) return;
    _brightness = target;
    notifyListeners();
    await _storage.setDarkMode(dark);
  }

  Future<void> setAccent(EnclineAccent accent) async {
    if (_accent == accent) return;
    _accent = accent;
    notifyListeners();
    await _storage.setAccentName(accent.key);
  }
}
