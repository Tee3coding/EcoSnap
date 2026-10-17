import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('EcoSnap Admin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: auth.logout,
          ),
        ],
      ),
      body: Center(
        child: Text('Admin dashboard\nSigned in as ${auth.user!.email}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall),
      ),
    );
  }
}