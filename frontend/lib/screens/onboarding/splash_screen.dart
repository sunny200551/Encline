import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../core/storage_service.dart';
import '../../core/theme_controller.dart';
import '../../theme/encline_tokens.dart';
import 'onboarding_screen.dart';
import '../shell/app_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final StorageService _storage = StorageService();
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeAndNavigate();
    });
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
    final duration = context.motionDuration(const Duration(milliseconds: 220));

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
    final colors = context.colors;
    final tokens = context.tokens;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(tokens.spaceXl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Semantics(
                  label: 'Encline security mark',
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                      border: Border.all(color: tokens.borderStrong, width: 1),
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      size: 36,
                      color: colors.primary,
                    ),
                  ),
                ),
                SizedBox(height: tokens.spaceXl),
                Text(
                  'ENCLINE',
                  style: context.textTheme.headlineLarge?.copyWith(
                    letterSpacing: 4,
                  ),
                ),
                SizedBox(height: tokens.spaceSm),
                Text(
                  'Ephemeral Rooms. Verifiable Privacy.',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium,
                ),
                SizedBox(height: tokens.spaceXl),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
