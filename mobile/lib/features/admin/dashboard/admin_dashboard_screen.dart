import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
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
import 'package:ecosnap/shared/widgets/brand.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class AdminDashboardScreen extends StatefulWidget {
  final int initialTab; // used by the design preview to open a given tab
  const AdminDashboardScreen({super.key, this.initialTab = 0});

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
  late int _index = widget.initialTab;

  static final _allTabs = <_Tab>[
    _Tab('Dashboard', Icons.grid_view_rounded, null, () => const DashboardPage()),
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

  static const _levelNames = {'super': 'Super admin', 'reviewer': 'Reviewer', 'moderator': 'Moderator'};

  // Left sidebar: brand, the tabs this level may open, and who is signed in
  Widget _sidebar(List<_Tab> tabs, int index, AuthProvider auth, {bool inDrawer = false}) {
    final c = context.colors;
    final s = context.scheme;
    return Container(
      width: 236,
      color: s.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Row(
                children: [
                  const BrandMark(size: 42),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('EcoSnap', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      Text('Admin', style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Material(
                        color: i == index ? s.primaryContainer : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setState(() => _index = i);
                            if (inDrawer) Navigator.of(context).pop();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Icon(tabs[i].icon, size: 22, color: i == index ? s.primary : c.muted),
                                const SizedBox(width: 14),
                                Text(tabs[i].title,
                                    style: TextStyle(fontSize: 14.5, fontWeight: i == index ? FontWeight.w800 : FontWeight.w500, color: i == index ? s.primary : s.onSurface)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  CircleAvatar(radius: 18, backgroundColor: s.primary, child: Text(auth.user!.name.isEmpty ? '?' : auth.user!.name[0].toUpperCase(), style: TextStyle(color: s.onPrimary, fontWeight: FontWeight.w800))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(auth.user!.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        StatusChip(_levelNames[auth.user!.adminRole] ?? 'Admin', tone: Tone.success),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.logout, size: 20), tooltip: 'Log out', onPressed: auth.logout),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    // Only the tabs this administrator's level allows
    final tabs = [for (final t in _allTabs) if (t.permission == null || auth.user!.can(t.permission!)) t];
    final index = _index.clamp(0, tabs.length - 1);

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final page = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1280), child: tabs[index].page()),
      );

      if (wide) {
        return Scaffold(
          body: Row(
            children: [
              _sidebar(tabs, index, auth),
              VerticalDivider(width: 1, color: context.colors.line),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 64,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          Text(tabs[index].title, style: Theme.of(context).textTheme.headlineSmall),
                          const Spacer(),
                          const ThemeMenuButton(),
                        ],
                      ),
                    ),
                    Expanded(child: page),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      // Narrow screens: the same sidebar slides in from the left
      return Scaffold(
        appBar: AppBar(
          title: Text(tabs[index].title, style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [ThemeMenuButton()],
        ),
        drawer: Drawer(width: 260, child: _sidebar(tabs, index, auth, inDrawer: true)),
        body: page,
      );
    });
  }
}
