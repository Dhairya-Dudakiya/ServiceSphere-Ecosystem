import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'core/config/hq_access_config.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';

import 'features/auth/screens/admin_login_screen.dart';
import 'features/dashboard/screens/admin_dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ServiceSphereAdminApp());
}

class ServiceSphereAdminApp extends StatelessWidget {
  const ServiceSphereAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ServiceSphere HQ',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasData) {
            final user = snapshot.data;
            if (user != null &&
                HqAccessConfig.isAuthorizedFounderEmail(user.email)) {
              return AdminDashboardScreen(key: ValueKey('hq_dash_${user.uid}'));
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              FirebaseAuth.instance.signOut();
            });
          }
          return const AdminLoginScreen(key: ValueKey('hq_login'));
        },
      ),
    );
  }
}
