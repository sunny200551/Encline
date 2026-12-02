import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../core/storage_service.dart';
import '../../core/theme_controller.dart';
import '../../theme/encline_tokens.dart';
import '../shell/app_shell.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  final StorageService _storage = StorageService();
  late final AnimationController _fadeController;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.reduceMotion) {
        _fadeController.value = 1.0;
      } else {
        _fadeController.forward();
      }
      _initializeAndNavigate();
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _initializeAndNavigate() async {
    final themeController = context.read<ThemeController>();
    final sessionController = context.read<RoomSessionController>();

    await Future.wait([
      themeController.initialized,
      sessionController.getOrCreateIdentityPublicKeyHex(),
    ]);
    final onboardingComplete = await _storage.isOnboardingComplete();

    // Non-blocking relay health warm-up
    sessionController.preWarmRelay();

    if (!mounted || _navigated) return;
    _navigated = true;

    final nextPage =
        onboardingComplete ? const AppShell() : const OnboardingScreen();
    final duration = context.motionDuration(const Duration(milliseconds: 200));

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => nextPage,
        transitionDuration: duration,
        transitionsBuilder: (_, animation, _, child) {
          if (duration == Duration.zero) return child;
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _fadeController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: 'Encline security mark',
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: tokens.surface1,
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                      border: Border.all(color: tokens.borderStrong, width: 1),
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      size: 32,
                      color: tokens.accentText,
                    ),
                  ),
                ),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'ENCLINE',
                  style: tokens.wordmarkStyle(fontSize: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
