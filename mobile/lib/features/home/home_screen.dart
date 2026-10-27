import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/history/history_tab.dart';
import 'package:ecosnap/features/home/dashboard_tab.dart';
import 'package:ecosnap/features/profile/profile_tab.dart';
import 'package:ecosnap/features/rewards/rewards_tab.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _titles = ['EcoSnap', 'Rewards', 'History', 'Profile'];
  int _index = 0;
  int _reload = 0; // changing this makes the tabs reload their data

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthProvider>().refreshUser();
    });
  }

  void _bump() {
    setState(() {
      _reload++;
    });
  }

  Future<void> _scan() async {
    final auth = context.read<AuthProvider>();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubmitScreen()));
    await auth.refreshUser();
    if (mounted) _bump();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: IndexedStack(
        index: _index,
        children: [
          DashboardTab(
            reloadToken: _reload,
            onSeeAll: () => setState(() {
              _index = 2;
            }),
          ),
          RewardsTab(reloadToken: _reload, onRedeemed: _bump),
          HistoryTab(reloadToken: _reload),
          const ProfileTab(),
        ],
      ),
      floatingActionButton: (_index == 0 || _index == 2)
          ? FloatingActionButton.extended(
              onPressed: _scan,
              icon: const Icon(Icons.photo_camera),
              label: const Text('Scan waste'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.card_giftcard), label: 'Rewards'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}