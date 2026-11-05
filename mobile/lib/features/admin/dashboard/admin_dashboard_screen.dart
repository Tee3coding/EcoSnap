import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/appearance_widgets.dart';
import 'package:ecosnap/features/admin/admins/admin_accounts_page.dart';
import 'package:ecosnap/features/admin/analytics/admin_analytics_page.dart';
import 'package:ecosnap/features/admin/audit/admin_audit_page.dart';
import 'package:ecosnap/features/admin/community/admin_community_page.dart';
import 'package:ecosnap/features/admin/dashboard/dashboard_page.dart';
import 'package:ecosnap/features/admin/motivation/admin_motivation_page.dart';
import 'package:ecosnap/features/admin/reports/admin_reports_page.dart';
import 'package:ecosnap/features/admin/review/review_page.dart';
import 'package:ecosnap/features/admin/rewards_management/admin_rewards_page.dart';
import 'package:ecosnap/features/admin/users/admin_users_page.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

// One admin tab. `permission` is what the administrator's level must include (null = everyone).
class _Tab {
  final String title;
  final IconData icon;
  final String? permission;
  final Widget Function() page;
  const _Tab(this.title, this.icon, this.permission, this.page);
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _index = 0;

  static final _allTabs = <_Tab>[
    _Tab('Dashboard', Icons.dashboard_outlined, null, () => const DashboardPage()),
    _Tab('Reviews', Icons.fact_check_outlined, 'review', () => const ReviewPage()),
    _Tab('Rewards', Icons.card_giftcard_outlined, 'rewards', () => const AdminRewardsPage()),
    _Tab('Users', Icons.people_outline, 'users', () => const AdminUsersPage()),
    _Tab('Community', Icons.forum_outlined, 'community', () => const AdminCommunityPage()),
    _Tab('Reports', Icons.flag_outlined, 'community', () => const AdminReportsPage()),
    _Tab('Analytics', Icons.bar_chart_outlined, 'analytics', () => const AdminAnalyticsPage()),
    _Tab('Messages', Icons.campaign_outlined, 'messages', () => const AdminMotivationPage()),
    _Tab('Audit log', Icons.history_edu_outlined, 'audit', () => const AdminAuditPage()),
    _Tab('Admins', Icons.admin_panel_settings_outlined, 'admins', () => const AdminAccountsPage()),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    // Only the tabs this administrator's level allows
    final tabs = [for (final t in _allTabs) if (t.permission == null || auth.user!.can(t.permission!)) t];
    final index = _index.clamp(0, tabs.length - 1);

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
                  child: Text('${auth.user!.email}${auth.user!.adminRole == null ? '' : '  (${auth.user!.adminRole})'}'),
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
                    selectedIndex: index,
                    onDestinationSelected: (i) => setState(() => _index = i),
                    labelType: NavigationRailLabelType.all,
                    scrollable: true,
                    destinations: [
                      for (final t in tabs) NavigationRailDestination(icon: Icon(t.icon), label: Text(t.title)),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: tabs[index].page()),
                ],
              )
            : tabs[index].page(),
        bottomNavigationBar: wide || tabs.length < 2
            ? null
            : NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: [
                  for (final t in tabs) NavigationDestination(icon: Icon(t.icon), label: t.title),
                ],
              ),
      );
    });
  }
}
