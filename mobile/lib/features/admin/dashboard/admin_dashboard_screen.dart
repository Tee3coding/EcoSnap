import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/appearance_widgets.dart';
import 'package:ecosnap/features/admin/analytics/admin_analytics_page.dart';
import 'package:ecosnap/features/admin/community/admin_community_page.dart';
import 'package:ecosnap/features/admin/dashboard/dashboard_page.dart';
import 'package:ecosnap/features/admin/motivation/admin_motivation_page.dart';
import 'package:ecosnap/features/admin/review/review_page.dart';
import 'package:ecosnap/features/admin/rewards_management/admin_rewards_page.dart';
import 'package:ecosnap/features/admin/users/admin_users_page.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _index = 0;

  static const _titles = ['Dashboard', 'Reviews', 'Rewards', 'Users', 'Community', 'Analytics', 'Messages'];
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.fact_check_outlined,
    Icons.card_giftcard_outlined,
    Icons.people_outline,
    Icons.forum_outlined,
    Icons.bar_chart_outlined,
    Icons.campaign_outlined,
  ];

  Widget _page() {
    switch (_index) {
      case 0:
        return const DashboardPage();
      case 1:
        return const ReviewPage();
      case 2:
        return const AdminRewardsPage();
      case 3:
        return const AdminUsersPage();
      case 4:
        return const AdminCommunityPage();
      case 5:
        return const AdminAnalyticsPage();
      default:
        return const AdminMotivationPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 800;
      return Scaffold(
        appBar: AppBar(
          title: const Text('EcoSnap Admin'),
          actions: [
            const ThemeMenuButton(),
            if (wide)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(auth.user!.email),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Log out',
              onPressed: auth.logout,
            ),
          ],
        ),
        body: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: (i) => setState(() => _index = i),
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (var i = 0; i < _titles.length; i++)
                        NavigationRailDestination(icon: Icon(_icons[i]), label: Text(_titles[i])),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: _page()),
                ],
              )
            : _page(),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: [
                  for (var i = 0; i < _titles.length; i++)
                    NavigationDestination(icon: Icon(_icons[i]), label: _titles[i]),
                ],
              ),
      );
    });
  }
}
