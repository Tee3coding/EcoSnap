import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();
    final initial = user.name.isEmpty ? '?' : user.name[0].toUpperCase();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(child: CircleAvatar(radius: 40, child: Text(initial, style: const TextStyle(fontSize: 32)))),
        const SizedBox(height: 12),
        Text(user.name, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        Text(user.email, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              const ListTile(leading: Icon(Icons.person_outline), title: Text('Role'), trailing: Text('Resident')),
              ListTile(
                leading: const Icon(Icons.stars_outlined),
                title: const Text('Points'),
                trailing: Text('${user.pointsBalance}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: auth.logout,
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
      ],
    );
  }
}