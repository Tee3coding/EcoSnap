import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/core/theme/appearance_widgets.dart';
import 'package:ecosnap/features/admin/admins/admin_accounts_page.dart';
import 'package:ecosnap/features/admin/analytics/admin_analytics_page.dart';
import 'package:ecosnap/features/admin/assistant/admin_assistant_page.dart';
import 'package:ecosnap/features/admin/audit/admin_audit_page.dart';
import 'package:ecosnap/features/admin/community/admin_community_page.dart';
import 'package:ecosnap/features/admin/dashboard/dashboard_page.dart';
import 'package:ecosnap/features/admin/locations/admin_locations_page.dart';
import 'package:ecosnap/features/admin/motivation/admin_motivation_page.dart';
import 'package:ecosnap/features/admin/reports/admin_reports_page.dart';
import 'package:ecosnap/features/admin/review/review_page.dart';
import 'package:ecosnap/features/admin/schedules/admin_my_branch_page.dart';
import 'package:ecosnap/features/admin/schedules/admin_schedules_page.dart';
import 'package:ecosnap/features/admin/rewards_management/admin_rewards_page.dart';
import 'package:ecosnap/features/admin/users/admin_users_page.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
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
// `heading` is the big title on the page (it differs from the sidebar label on some pages).
class _Tab {
  final String title;
  final String heading;
  final IconData icon;
  final String? permission;
  final Widget Function() page;
  const _Tab(this.title, this.heading, this.icon, this.permission, this.page);
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late int _index = widget.initialTab;
  final _header = ValueNotifier<AdminHeader?>(null);
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _openReports = 0;

  static final _allTabs = <_Tab>[
    _Tab('Dashboard', 'Overview', Icons.grid_view_outlined, 'dashboard', () => const DashboardPage()),
    _Tab('Reviews', 'Submissions', Icons.fact_check_outlined, 'review', () => const ReviewPage()),
    _Tab('Rewards', 'Rewards', Icons.card_giftcard_outlined, 'rewards', () => const AdminRewardsPage()),
    _Tab('Locations', 'Drop-off locations', Icons.place_outlined, 'locations', () => const AdminLocationsPage()),
    _Tab('Schedules', 'Schedules', Icons.calendar_month_outlined, 'schedules', () => const AdminSchedulesPage()),
    _Tab('My branch', 'My branch', Icons.storefront_outlined, 'branch', () => const AdminMyBranchPage()),
    _Tab('Users', 'Users', Icons.people_outline, 'users', () => const AdminUsersPage()),
    _Tab('Community', 'Posts', Icons.chat_bubble_outline, 'community', () => const AdminCommunityPage()),
    _Tab('Reports', 'Reports', Icons.flag_outlined, 'community', () => const AdminReportsPage()),
    _Tab('Analytics', 'Analytics', Icons.bar_chart_outlined, 'analytics', () => const AdminAnalyticsPage()),
    _Tab('Messages', 'Messages', Icons.campaign_outlined, 'messages', () => const AdminMotivationPage()),
    _Tab('Assistant', 'Assistant', Icons.menu_book_outlined, 'messages', () => const AdminAssistantPage()),
    _Tab('Audit log', 'Audit log', Icons.format_list_bulleted, 'audit', () => const AdminAuditPage()),
    _Tab('Admins', 'Administrators', Icons.shield_outlined, 'admins', () => const AdminAccountsPage()),
  ];

  static const _levelNames = {'super': 'Super admin', 'reviewer': 'Reviewer', 'moderator': 'Moderator', 'branch_manager': 'Branch manager'};

  @override
  void initState() {
    super.initState();
    _loadBadge();
  }

  @override
  void dispose() {
    _header.dispose();
    super.dispose();
  }

  // Number of open reports, shown as a red badge next to "Reports"
  Future<void> _loadBadge() async {
    final auth = context.read<AuthProvider>();
    if (auth.user?.can('community') != true) return;
    try {
      final res = await auth.api.get('/admin/reports?status=open&limit=1');
      if (mounted) setState(() => _openReports = (res['total'] as num?)?.toInt() ?? 0);
    } catch (_) {}
  }

  void _select(int i) {
    setState(() => _index = i);
    _header.value = null;
    _loadBadge();
  }

  // Left sidebar: brand, the tabs this level may open, and who is signed in
  Widget _sidebar(List<_Tab> tabs, int index, AuthProvider auth, {bool inDrawer = false}) {
    final c = context.colors;
    final s = context.scheme;
    return Container(
      width: 252,
      color: s.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 20, 20),
              child: Row(
                children: [
                  const BrandMark(size: 44),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('EcoSnap', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      Text('Admin', style: TextStyle(fontSize: 12.5, color: c.muted)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.5),
                      child: Material(
                        color: i == index ? s.primaryContainer : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            _select(i);
                            if (inDrawer) Navigator.of(context).pop();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                            child: Row(
                              children: [
                                Icon(tabs[i].icon, size: 22, color: i == index ? s.primary : c.muted),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(tabs[i].title,
                                      style: TextStyle(fontSize: 15, fontWeight: i == index ? FontWeight.w800 : FontWeight.w500, color: i == index ? s.primary : s.onSurface)),
                                ),
                                if (tabs[i].title == 'Reports' && _openReports > 0)
                                  Container(
                                    constraints: const BoxConstraints(minWidth: 22),
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(99)),
                                    child: Text(_openReports > 99 ? '99+' : '$_openReports',
                                        textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                                  ),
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
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(18)),
              child: Row(
                children: [
                  LetterAvatar(name: auth.user!.name, radius: 19),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(auth.user!.isBranchManager ? (auth.user!.username ?? auth.user!.name) : auth.user!.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        StatusChip(_levelNames[auth.user!.adminRole] ?? 'Admin', tone: Tone.success),
                      ],
                    ),
                  ),
                  IconButton(icon: Icon(Icons.logout, size: 20, color: c.muted), tooltip: 'Log out', onPressed: auth.logout),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Title, the page's own buttons and the appearance switch
  Widget _topBar(_Tab tab, {required bool wide}) {
    final c = context.colors;
    return ValueListenableBuilder<AdminHeader?>(
      valueListenable: _header,
      builder: (context, h, _) {
        final title = Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            if (h?.onBack != null)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Back', onPressed: h!.onBack),
              ),
            Flexible(child: Text(h?.title ?? tab.heading, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: wide ? 32 : 26, fontWeight: FontWeight.w800, height: 1.2))),
            if (h?.subtitle != null) ...[
              const SizedBox(width: 14),
              Flexible(child: Text(h!.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 15))),
            ],
          ],
        );
        final actions = Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (h?.onSearch != null && wide) HeaderSearch(key: ValueKey(h!.owner), onChanged: h.onSearch!, hint: h.searchHint),
            Container(
              decoration: BoxDecoration(color: context.scheme.surface, shape: BoxShape.circle),
              child: const ThemeToggleButton(filled: false),
            ),
            ...?h?.actions,
          ],
        );
        if (!wide) {
          // Phone layout: menu, title and the appearance switch on one line, the page's buttons under it
          final extra = h?.actions ?? const <Widget>[];
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(icon: const Icon(Icons.menu), tooltip: 'Menu', onPressed: () => _scaffoldKey.currentState?.openDrawer()),
                    Expanded(child: Align(alignment: Alignment.centerLeft, child: title)),
                    Container(decoration: BoxDecoration(color: context.scheme.surface, shape: BoxShape.circle), child: const ThemeToggleButton(filled: false)),
                  ],
                ),
                if (extra.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 12, top: 6), child: Wrap(spacing: 12, runSpacing: 8, children: extra)),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 14),
          child: Row(
            children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: title)),
              const SizedBox(width: 16),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: actions),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    // Only the tabs this administrator's level allows
    final tabs = [for (final t in _allTabs) if (t.permission == null || auth.user!.can(t.permission!)) t];
    final index = _index.clamp(0, tabs.length - 1);
    final tab = tabs[index];

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      // Each tab has its own navigator so detail pages open inside the content area, next to the sidebar
      final body = AdminChrome(
        header: _header,
        goTo: (title) {
          final i = tabs.indexWhere((t) => t.title == title);
          if (i >= 0) _select(i);
        },
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              children: [
                _topBar(tab, wide: wide),
                Expanded(
                  child: Navigator(
                    key: ValueKey('admin-tab-$index'),
                    onGenerateRoute: (_) => MaterialPageRoute(
                      builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: tab.page()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      if (wide) {
        return Scaffold(
          key: _scaffoldKey,
          body: Row(
            children: [
              _sidebar(tabs, index, auth),
              VerticalDivider(width: 1, color: context.colors.line),
              Expanded(child: body),
            ],
          ),
        );
      }

      // Narrow screens: the same sidebar slides in from the left
      return Scaffold(
        key: _scaffoldKey,
        drawer: Drawer(width: 270, child: _sidebar(tabs, index, auth, inDrawer: true)),
        body: SafeArea(child: body),
      );
    });
  }
}
