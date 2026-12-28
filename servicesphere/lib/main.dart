import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:servicesphere/core/services/notification_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/features/splash/splash_screen.dart';
import 'firebase_options.dart';

final GlobalKey<NavigatorState> customerNavigatorKey =
    GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await NotificationService().initNotifications();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseLight = ThemeData.light().textTheme;
    final baseDark = ThemeData.dark().textTheme;

    return MaterialApp(
      navigatorKey: customerNavigatorKey,
      title: 'Service Sphere',
      theme: AppTheme.buildLight(baseLight),
      darkTheme: AppTheme.buildDark(baseDark),
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      home: const SplashScreen(),
    );
  }
}
