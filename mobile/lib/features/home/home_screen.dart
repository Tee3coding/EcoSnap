import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthProvider>().refreshUser();
    });
  }

  Future<void> _scan() async {
    final auth = context.read<AuthProvider>();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubmitScreen()));
    await auth.refreshUser();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(
        title: const Text('EcoSnap'),
        actions: [
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Log out', onPressed: auth.logout),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: auth.refreshUser,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Text('Hello, ${user.name}',
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('Points: ${user.pointsBalance}',
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Points are added after an administrator confirms your recycling.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _scan,
              icon: const Icon(Icons.photo_camera),
              label: const Text('Scan waste'),
            ),
          ],
        ),
      ),
    );
  }
}