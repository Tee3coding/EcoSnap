import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('EcoSnap'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: auth.logout,
          ),
        ],
      ),
      body: Center(
        child: Text('Hello, ${user.name}\nPoints: ${user.pointsBalance}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall),
      ),
    );
  }
}