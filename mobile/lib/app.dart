import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/core/theme/theme_provider.dart';
import 'package:ecosnap/features/admin/dashboard/admin_dashboard_screen.dart';
import 'package:ecosnap/features/chat/chat_layer.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/auth/presentation/login_screen.dart';
import 'package:ecosnap/features/home/home_screen.dart';

class EcoSnapApp extends StatelessWidget {
  const EcoSnapApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeProvider>().mode;
    return MaterialApp(
      title: 'EcoSnap',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      navigatorKey: navigatorKey,
      // the assistant button floats over every resident screen (it hides itself for everyone else)
      builder: (context, child) => ChatLayer(child: child ?? const SizedBox.shrink()),
      home: const AuthGate(),
    );
  }
}

// Shows the right screen depending on login state and role
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    switch (auth.status) {
      case AuthStatus.checking:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.signedOut:
        // On the website only administrators can log in
        return LoginScreen(adminOnly: kIsWeb);
      case AuthStatus.signedIn:
        if (auth.user!.isAdmin) return const AdminDashboardScreen();
        if (kIsWeb) return const NotAdminScreen();
        return const HomeScreen();
    }
  }
}

class NotAdminScreen extends StatelessWidget {
  const NotAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This website is for administrators only.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: context.read<AuthProvider>().logout,
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}
