import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/room_session_controller.dart';
import '../../core/safety_number.dart';
import '../../core/storage_service.dart';
import '../../core/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/encline_tokens.dart';
import '../../widgets/identicon.dart';
import '../../widgets/ui/encline_buttons.dart';
import '../../widgets/ui/encline_card.dart';
import '../../widgets/ui/encline_chip.dart';
import '../shell/app_shell.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  final StorageService _storage = StorageService();
  int _currentStep = 0;

  static const int _totalSteps = 3;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await _storage.setOnboardingComplete(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AppShell()),
    );
  }

  void _goToStep(int step) {
    final duration = context.motionDuration(const Duration(milliseconds: 220));
    if (duration == Duration.zero) {
      _pageController.jumpToPage(step);
    } else {
      _pageController.animateToPage(
        step,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: EdgeInsets.all(tokens.spaceXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.shield_outlined,
                              color: colors.primary, size: 22),
                          SizedBox(width: tokens.spaceSm),
                          Text(
                            'ENCLINE',
                            style: context.textTheme.titleLarge?.copyWith(
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                  SizedBox(height: tokens.spaceSm),
                  Text(
                    'Step ${_currentStep + 1} of $_totalSteps',
                    style: context.textTheme.labelMedium,
                  ),
                  SizedBox(height: tokens.spaceSm),
                  Row(
                    children: List.generate(_totalSteps, (index) {
                      final active = index <= _currentStep;
                      return Expanded(
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(
                            right: index < _totalSteps - 1 ? 6 : 0,
                          ),
                          decoration: BoxDecoration(
                            color: active ? colors.primary : tokens.borderSubtle,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    }),
                  ),
                  SizedBox(height: tokens.spaceLg),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (idx) => setState(() => _currentStep = idx),
                      children: [
                        _buildStepPrivacy(context),
                        _buildStepKeys(context),
                        _buildStepSetup(context),
                      ],
                    ),
                  ),
                  SizedBox(height: tokens.spaceLg),
                  Row(
                    children: [
                      if (_currentStep > 0) ...[
                        Expanded(
                          child: EnclineSecondaryButton(
                            label: 'Back',
                            onPressed: () => _goToStep(_currentStep - 1),
                          ),
                        ),
                        SizedBox(width: tokens.spaceMd),
                      ],
                      Expanded(
                        flex: 2,
                        child: EnclinePrimaryButton(
                          label: _currentStep == _totalSteps - 1
                              ? 'Enter Encline'
                              : 'Continue',
                          icon: _currentStep == _totalSteps - 1
                              ? Icons.check
                              : Icons.arrow_forward,
                          onPressed: () {
                            if (_currentStep < _totalSteps - 1) {
                              _goToStep(_currentStep + 1);
                            } else {
                              _finishOnboarding();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepPrivacy(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EnclineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline, size: 36, color: colors.primary),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'What stays private',
                  style: context.textTheme.headlineMedium,
                ),
                SizedBox(height: tokens.spaceSm),
                Text(
                  'Encline connects two peers inside temporary rooms with no accounts, phone numbers, or central message database.',
                  style: context.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          _OnboardingPoint(
            icon: Icons.cloud_off_outlined,
            title: 'Zero message history on relays',
            subtitle:
                'Messages travel encrypted peer-to-peer over WebRTC, or encrypted end-to-end through the relay when direct links are blocked.',
          ),
          SizedBox(height: tokens.spaceSm),
          _OnboardingPoint(
            icon: Icons.delete_sweep_outlined,
            title: 'Local shredding on exit',
            subtitle:
                'Destroying or expiring a room overwrites and deletes local logs from your device.',
          ),
        ],
      ),
    );
  }

  Widget _buildStepKeys(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EnclineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.link, size: 36, color: colors.primary),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'How keys work',
                  style: context.textTheme.headlineMedium,
                ),
                SizedBox(height: tokens.spaceSm),
                Text(
                  'Every room derives a fresh symmetric key using X25519 + ChaCha20-Poly1305, signed by your Ed25519 device identity.',
                  style: context.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          _OnboardingPoint(
            icon: Icons.qr_code_2_outlined,
            title: 'Verify safety numbers',
            subtitle:
                'Initial public keys pass through the relay. Always compare your 60-digit safety number or QR code in person or via a trusted channel.',
          ),
          SizedBox(height: tokens.spaceSm),
          _OnboardingPoint(
            icon: Icons.key_outlined,
            title: 'Protected key storage',
            subtitle:
                'Native apps protect your identity key in hardware-backed storage. Web sessions keep private keys strictly in memory.',
          ),
        ],
      ),
    );
  }

  Widget _buildStepSetup(BuildContext context) {
    final tokens = context.tokens;
    final themeController = context.watch<ThemeController>();
    final sessionController = context.watch<RoomSessionController>();
    final pubKey = sessionController.myIdentityPublicKeyHex ?? '';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Set up your workspace',
            style: context.textTheme.headlineMedium,
          ),
          SizedBox(height: tokens.spaceSm),
          Text(
            'Choose your appearance and confirm your local identity fingerprint.',
            style: context.textTheme.bodyMedium,
          ),
          SizedBox(height: tokens.spaceLg),
          EnclineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appearance', style: context.textTheme.titleMedium),
                SizedBox(height: tokens.spaceMd),
                Wrap(
                  spacing: tokens.spaceSm,
                  runSpacing: tokens.spaceSm,
                  children: [
                    EnclineChoiceChip(
                      label: 'Dark',
                      icon: Icons.dark_mode_outlined,
                      selected: themeController.isDarkMode,
                      onSelected: () => themeController.setDarkMode(true),
                    ),
                    EnclineChoiceChip(
                      label: 'Light',
                      icon: Icons.light_mode_outlined,
                      selected: !themeController.isDarkMode,
                      onSelected: () => themeController.setDarkMode(false),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spaceLg),
                Text('Accent', style: context.textTheme.titleMedium),
                SizedBox(height: tokens.spaceSm),
                Wrap(
                  spacing: tokens.spaceSm,
                  runSpacing: tokens.spaceSm,
                  children: EnclineAccent.values.map((accent) {
                    final previewColor =
                        AppTheme.primaryFor(themeController.brightness, accent);
                    final isSelected = themeController.accent == accent;
                    return Semantics(
                      button: true,
                      selected: isSelected,
                      label: '${accent.label} accent',
                      child: InkWell(
                        onTap: () => themeController.setAccent(accent),
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? previewColor
                                : context.colors.surface,
                            borderRadius:
                                BorderRadius.circular(tokens.radiusMd),
                            border: Border.all(
                              color: isSelected
                                  ? previewColor
                                  : tokens.borderSubtle,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? context.colors.onPrimary
                                      : previewColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                accent.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? context.colors.onPrimary
                                      : tokens.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          EnclineCard(
            child: Row(
              children: [
                IdenticonWidget(publicKeyHex: pubKey, size: 44),
                SizedBox(width: tokens.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Identity Fingerprint',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pubKey.isEmpty
                            ? 'Generating Ed25519 key...'
                            : SafetyNumber.shortFingerprint(pubKey),
                        style: tokens.monoStyle(
                          fontSize: 12.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPoint extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _OnboardingPoint({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = context.colors;

    return EnclineCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 22),
          SizedBox(width: tokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(subtitle, style: context.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
