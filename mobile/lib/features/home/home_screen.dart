import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';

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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Hello, ${user.name}', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text('Points: ${user.pointsBalance}'),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const SubmitScreen())),
                icon: const Icon(Icons.photo_camera),
                label: const Text('Scan waste'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}