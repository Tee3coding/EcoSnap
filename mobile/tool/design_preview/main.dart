// Design preview: opens any screen with demo data, no backend or database needed.
//   flutter run -d web-server --web-port 5002 -t tool/design_preview/main.dart
// Then open http://localhost:5002/?as=resident&screen=home   (see _screens for the names)
//   as=admin|resident   theme=dark|light   tab=0..3 (home tab or admin tab)
import 'package:flutter/material.dart';
import 'package:ecosnap/features/locations/dropoff_screen.dart';
import 'package:ecosnap/features/chat/chat_layer.dart';
import 'package:ecosnap/features/schedule/booking_screen.dart';
import 'package:ecosnap/features/schedule/schedule_screen.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/core/theme/theme_provider.dart';
import 'package:ecosnap/features/admin/community/admin_post_comments_screen.dart';
import 'package:ecosnap/features/admin/dashboard/admin_dashboard_screen.dart';
import 'package:ecosnap/features/admin/review/review_detail_screen.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/auth/presentation/forgot_password_screen.dart';
import 'package:ecosnap/features/auth/presentation/login_screen.dart';
import 'package:ecosnap/features/auth/presentation/register_screen.dart';
import 'package:ecosnap/features/community/blocked_users_screen.dart';
import 'package:ecosnap/features/community/create_post_screen.dart';
import 'package:ecosnap/features/community/edit_profile_screen.dart';
import 'package:ecosnap/features/community/follow_list_screen.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/post_search_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_search_screen.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/home/home_screen.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/features/notifications/notification_settings_screen.dart';
import 'package:ecosnap/features/notifications/notifications_screen.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';
import 'package:ecosnap/features/submission/presentation/submission_result_screen.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';
import 'package:ecosnap/shared/models/app_user.dart';
import 'package:ecosnap/shared/models/submission_result.dart';
import 'fake_api.dart';

class _PreviewAuth extends AuthProvider {
  _PreviewAuth(bool admin, {bool branch = false}) : super(api: FakeApi(admin: admin, branch: branch)) {
    user = branch
        ? AppUser.fromJson({
            'id': 9,
            'name': 'Suria KLCC branch',
            'email': 'suria.klcc@branch.ecosnap.local',
            'username': 'suria.klcc',
            'role': 'admin',
            'pointsBalance': 0,
            'adminRole': 'branch_manager',
            'permissions': FakeApi.branchPermissions,
            'branch': {'id': 1, 'name': 'Suria KLCC'}
          })
        : admin
        ? AppUser.fromJson({
            'id': 1,
            'name': 'Admin',
            'email': 'admin@ecosnap.com',
            'role': 'admin',
            'pointsBalance': 0,
            'adminRole': 'super',
            'permissions': FakeApi.permissions
          })
        : AppUser.fromJson({'id': 4, 'name': 'Ben Tan', 'email': 'ben@example.com', 'role': 'user', 'pointsBalance': 1240});
    status = AuthStatus.signedIn;
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> refreshUser() async {}

  @override
  Future<void> logout() async {}
}

// A photo approved without an administrator: points on hold, Schedule drop-off available
SubmissionResult _autoResult() => SubmissionResult.fromJson({
      'id': 12,
      'status': 'auto_approved',
      'category': 'plastic',
      'confidence': 0.94,
      'itemDescription': 'Water bottle',
      'reason': null,
      'quantity': 2,
      'pointsAwarded': 0,
      'pointsHeld': 120,
      'dropOffBy': '2026-12-01',
      'canSchedule': true,
      'message': 'Your photo is clear. Drop the item off at a branch to receive your points.'
    });

SubmissionResult _result(bool ok) => SubmissionResult.fromJson(ok
    ? {
        'id': 1,
        'status': 'pending_review',
        'category': 'plastic',
        'confidence': 0.92,
        'itemDescription': 'Water bottle',
        'reason': 'A clear plastic bottle.',
        'quantity': 2,
        'pointsAwarded': 0,
        'message': 'An administrator will confirm your item and give you the points.'
      }
    : {
        'id': 2,
        'status': 'rejected',
        'category': null,
        'confidence': 0.3,
        'itemDescription': null,
        'reason': 'Blurry',
        'quantity': 1,
        'pointsAwarded': 0,
        'message': 'The photo was too blurry to recognise the item.'
      });

final _screens = <String, Widget Function(int tab)>{
  'home': (t) => const HomeScreen(),
  'login': (t) => const LoginScreen(),
  'admin-login': (t) => const LoginScreen(adminOnly: true),
  'register': (t) => const RegisterScreen(),
  'forgot': (t) => const ForgotPasswordScreen(),
  'scan': (t) => const SubmitScreen(),
  'result-ok': (t) => SubmissionResultScreen(result: _result(true)),
  'result-bad': (t) => SubmissionResultScreen(result: _result(false)),
  'result-auto': (t) => SubmissionResultScreen(result: _autoResult()),
  'schedule': (t) => const ScheduleScreen(submissionId: 12),
  'booking': (t) => const BookingScreen(bookingId: 1),
  'history': (t) => const HistoryScreen(),
  'vouchers': (t) => const VouchersScreen(),
  'create-post': (t) => const CreatePostScreen(),
  'post': (t) => const PostDetailScreen(postId: 1),
  'search': (t) => const PostSearchScreen(),
  'people': (t) => const UserSearchScreen(),
  'user': (t) => const UserProfileScreen(userId: 2),
  'edit-profile': (t) => const EditProfileScreen(),
  'followers': (t) => const FollowListScreen(userId: 4, mode: 'followers', title: 'Followers'),
  'leaderboard': (t) => const LeaderboardScreen(),
  'guide': (t) => const RecyclingGuideScreen(),
  'notifications': (t) => const NotificationsScreen(),
  'notification-settings': (t) => const NotificationSettingsScreen(),
  'blocked': (t) => const BlockedUsersScreen(),
  'admin': (t) => AdminDashboardScreen(initialTab: t),
  'review-detail': (t) => const ReviewDetailScreen(submissionId: 57),
  'user-detail': (t) => const UserDetailScreen(userId: 4),
  'dropoff': (t) => const DropoffScreen(),
  'post-comments': (t) => const AdminPostCommentsScreen(postId: 1),
};

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final q = Uri.base.queryParameters;
  final branch = q['as'] == 'branch'; // a branch manager (the website only)
  final admin = q['as'] == 'admin' || branch;
  final screen = q['screen'] ?? (admin ? 'admin' : 'home');
  final tab = int.tryParse(q['tab'] ?? '') ?? 0;
  final theme = ThemeProvider();
  theme.mode = q['theme'] == 'dark' ? ThemeMode.dark : ThemeMode.light;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _PreviewAuth(admin, branch: branch)),
        ChangeNotifierProvider<ThemeProvider>.value(value: theme),
      ],
      child: Builder(builder: (context) {
        final mode = context.watch<ThemeProvider>().mode;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          navigatorKey: navigatorKey,
          builder: (context, child) => ChatLayer(child: child ?? const SizedBox.shrink()),
          home: Builder(builder: (context) {
            // Home tabs: switch to the requested one after the first frame
            if (screen == 'home' && tab != 0) {
              WidgetsBinding.instance.addPostFrameCallback((_) => homeTabRequest.value = tab);
            }
            return (_screens[screen] ?? _screens['home']!)(tab);
          }),
        );
      }),
    ),
  );
}
