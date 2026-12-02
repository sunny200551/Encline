import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/navigation_state.dart';
import 'core/room_session_controller.dart';
import 'core/theme_controller.dart';
import 'screens/onboarding/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EnclineApp());
}

class EnclineApp extends StatelessWidget {
  const EnclineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeController()),
        ChangeNotifierProvider(create: (_) => RoomSessionController()),
        ChangeNotifierProvider(create: (_) => AppNavigationState()),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            title: 'Encline',
            debugShowCheckedModeBanner: false,
            theme: themeController.themeData,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
