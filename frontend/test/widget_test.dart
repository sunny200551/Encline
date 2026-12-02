import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/core/navigation_state.dart';
import 'package:frontend/core/room_session_controller.dart';
import 'package:frontend/core/storage_service.dart';
import 'package:frontend/core/theme_controller.dart';
import 'package:frontend/main.dart';
import 'package:frontend/screens/onboarding/onboarding_screen.dart';
import 'package:frontend/screens/security/security_center_screen.dart';
import 'package:frontend/screens/shell/app_shell.dart';

Future<void> _pumpTestApp(
  WidgetTester tester, {
  required Widget child,
  required Size size,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final storage = StorageService(secureStore: InMemoryKeyStore());
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeController(storage: storage)),
        ChangeNotifierProvider(
          create: (_) => RoomSessionController(storage: storage),
        ),
        ChangeNotifierProvider(create: (_) => AppNavigationState()),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            theme: themeController.themeData,
            builder: (context, widget) {
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: widget ?? const SizedBox.shrink(),
              );
            },
            home: child,
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Encline',
      packageName: 'com.encline.app.frontend',
      version: '1.0.2',
      buildNumber: '5',
      buildSignature: '',
    );
  });

  testWidgets('App initialization and splash screen smoke test',
      (WidgetTester tester) async {
    await tester.pumpWidget(const EnclineApp());
    expect(find.text('ENCLINE'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('Adaptive shell switches across 390px, 820px, and 1440px',
      (WidgetTester tester) async {
    // 390px: bottom navigation with 4 destinations
    await _pumpTestApp(
      tester,
      size: const Size(390, 844),
      child: const AppShell(),
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Chats'), findsOneWidget);
    expect(find.text('Contacts'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // 820px: 2-pane layout (no bottom nav, no 3rd inspector pane)
    await _pumpTestApp(
      tester,
      size: const Size(820, 1024),
      child: const AppShell(),
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Encline Private Workspace'), findsOneWidget);
    expect(find.text('Session Inspector'), findsNothing);

    // 1440px: 3-pane layout (>= 1280px: sidebar + workspace + Session Inspector)
    await _pumpTestApp(
      tester,
      size: const Size(1440, 900),
      child: const AppShell(),
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Encline Private Workspace'), findsOneWidget);
    expect(find.text('Session Inspector'), findsOneWidget);
    // Cipher Suite must live in Security Center only (no duplicates in Inspector)
    expect(find.text('Cipher Suite'), findsNothing);

    // 1279px falls into 2-pane mode without Inspector rail
    await _pumpTestApp(
      tester,
      size: const Size(1279, 900),
      child: const AppShell(),
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Encline Private Workspace'), findsOneWidget);
    expect(find.text('Session Inspector'), findsNothing);
  });

  testWidgets('Onboarding walks through 3 privacy & key setup steps',
      (WidgetTester tester) async {
    await _pumpTestApp(
      tester,
      size: const Size(400, 844),
      child: const OnboardingScreen(),
    );

    expect(find.text('What stays private'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('How keys work'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Set up your workspace'), findsOneWidget);
    expect(find.text('Enter Encline'), findsOneWidget);
  });

  testWidgets('Security Center hides server config and scales cleanly at 200%',
      (WidgetTester tester) async {
    await _pumpTestApp(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      child: const SecurityCenterScreen(),
    );

    expect(find.text('Security Center'), findsOneWidget);
    expect(find.text('Identity Fingerprint'), findsOneWidget);
    expect(find.text('Wipe All Local Data'), findsOneWidget);
    expect(find.textContaining('Signaling Server'), findsNothing);
    expect(find.textContaining('Render'), findsNothing);
  });
}
