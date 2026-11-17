import 'dart:convert';
import 'dart:typed_data';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:ecosnap/core/network/api_client.dart';

// Demo data for the design preview: every screen can be opened without a backend or database.
const _photoB64 = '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';
final photoUrl = 'data:image/jpeg;base64,$_photoB64';

Map<String, dynamic> _author(int id, String name) =>
    {'id': id, 'name': name, 'avatarUrl': null, 'email': '${name.split(' ').first.toLowerCase()}@example.com'};

Map<String, dynamic> _post(int id, int authorId, String author, String text,
        {bool image = false, int likes = 0, int comments = 0, bool liked = false, bool own = false, bool edited = false}) =>
    {
      'id': id,
      'content': text,
      'imageUrl': image ? photoUrl : null,
      'createdAt': DateTime.now().subtract(Duration(minutes: id * 40)).toUtc().toIso8601String(),
      'editedAt': edited ? DateTime.now().toUtc().toIso8601String() : null,
      'commentCount': comments,
      'likeCount': likes,
      'likedByMe': liked,
      'isOwn': own,
      'author': _author(authorId, author),
    };

String _ymd(int daysFromToday) {
  final d = DateTime.now().add(Duration(days: daysFromToday));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String _plus30(String time) {
  final m = int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3)) + 30;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

Map<String, dynamic> _booking(int id, String status, String name, String email, String category, int qty, int points, String date, String time, String place) => {
      'id': id,
      'submissionId': 20 + id,
      'status': status,
      'date': date,
      'time': time,
      'endTime': _plus30(time),
      'canChange': status == 'scheduled',
      'location': {'id': 1, 'name': place, 'address': 'Kuala Lumpur City Centre, Kuala Lumpur', 'area': 'Kuala Lumpur', 'latitude': 3.1579, 'longitude': 101.7116, 'hours': '10:00 - 22:00'},
      'resident': {'id': 4, 'name': name, 'email': email},
      'item': {'description': 'Water bottle', 'category': category.toLowerCase(), 'quantity': qty},
      'points': points,
      'dropOffBy': _ymd(11),
    };

String _ago(int hours) => DateTime.now().subtract(Duration(hours: hours)).toUtc().toIso8601String();

class FakeApi extends ApiClient {
  final bool admin;
  final bool branch; // a branch manager (Suria KLCC) instead of the super administrator
  FakeApi({this.admin = false, this.branch = false});

  static const permissions = ['review', 'rewards', 'analytics', 'users', 'community', 'messages', 'audit', 'admins', 'export', 'locations', 'schedules', 'dashboard'];
  static const branchPermissions = ['schedules', 'branch'];

  Map<String, dynamic> get _me => branch
      ? {'id': 9, 'name': 'Suria KLCC branch', 'email': 'suria.klcc@branch.ecosnap.local', 'username': 'suria.klcc', 'role': 'admin', 'pointsBalance': 0, 'adminRole': 'branch_manager', 'permissions': branchPermissions, 'branch': {'id': 1, 'name': 'Suria KLCC'}}
      : admin
      ? {'id': 1, 'name': 'Admin', 'email': 'admin@ecosnap.com', 'role': 'admin', 'pointsBalance': 0, 'adminRole': 'super', 'permissions': permissions}
      : {'id': 4, 'name': 'Ben Tan', 'email': 'ben@example.com', 'role': 'user', 'pointsBalance': 1240};

  List<Map<String, dynamic>> get _posts => [
        _post(1, 2, 'Aisha Rahman', 'Sorted two weeks of plastic today! The bottle bank near the park is open late. #plastic #sunday',
            image: true, likes: 24, comments: 6, liked: true),
        _post(2, 3, 'Daniel Wong', 'Anyone know where to drop old electronics? #ewaste', likes: 3, comments: 9, edited: true),
        _post(3, 4, 'Ben Tan', 'Found a great place to recycle glass near the market! #glass #tips', image: true, likes: 8, comments: 2, own: true),
      ];

  Map<String, dynamic> _submission(int id, String status, {String? ai = 'plastic', int qty = 2, bool low = false, bool auto = false}) => {
        'id': id,
        'status': status,
        'confidence': low ? 0.71 : 0.92,
        'lowConfidence': low,
        'itemDescription': 'Water bottle',
        'reason': 'The photo shows a clear plastic bottle.',
        'quantity': qty,
        'isContaminated': false,
        'imageQuality': 'good',
        'pointsAwarded': status == 'approved' ? qty * 10 : 0,
        'rejectionReason': status == 'rejected' ? 'Blurry photo' : null,
        'submittedAt': _ago(id % 20 + 1),
        'reviewedAt': null,
        'userId': 4,
        'userName': ['Ben Tan', 'Eva Kumar', 'Aisha Rahman', 'Grace Lee'][id % 4],
        'userEmail': 'ben@example.com',
        'userAvatarUrl': null,
        'aiCategory': ai,
        'finalCategory': status == 'approved' ? ai : null,
        'autoRejected': auto,
      };

  Map<String, dynamic> _user(int id, String n, int pts, bool on, {String role = 'user', int warns = 0}) => {
        'id': id,
        'name': n,
        'email': '${n.split(' ').first.toLowerCase()}@example.com',
        'avatarUrl': null,
        'role': role,
        'pointsBalance': pts,
        'isActive': on,
        'createdAt': _ago(900),
        'lastLoginAt': _ago(5),
        'submissions': 48,
        'approved': 41,
        'warningCount': warns,
      };

  Map<String, dynamic> _comment(int id, String name, String text,
          {bool own = false, int likes = 0, bool liked = false, String? replyTo, List<Map<String, dynamic>> replies = const []}) =>
      {
        'id': id,
        'content': text,
        'createdAt': _ago(id),
        'editedAt': null,
        'likeCount': likes,
        'likedByMe': liked,
        'replyToName': replyTo,
        'isOwn': own,
        'canDelete': own,
        'author': _author(id + 1, name),
        'replies': replies
      };

  Map<String, dynamic> _person(int id, String n, bool f, bool fy) => {'id': id, 'name': n, 'avatarUrl': null, 'bio': '', 'isFollowing': f, 'followsYou': fy, 'isMe': false};

  Map<String, dynamic> _route(String path) {
    final p = path.split('?').first;
    final q = Uri.parse('http://x$path').queryParameters;

    // ---------------- account
    if (p == '/auth/me') return {'user': _me};

    // ---------------- resident
    if (p == '/me/impact') {
      return {
        'totalSubmissions': 51,
        'waiting': 2,
        'approved': 41,
        'rejected': 8,
        'itemsRecycled': 48,
        'pointsEarned': 1500,
        'byCategory': [
          {'category': 'plastic', 'items': 16, 'submissions': 9},
          {'category': 'paper', 'items': 10, 'submissions': 6},
          {'category': 'metal', 'items': 7, 'submissions': 4}
        ]
      };
    }
    if (p == '/me/submissions') {
      return {
        'items': [
          {..._submission(12, 'auto_approved', ai: 'plastic', qty: 2), 'pointsHeld': 120, 'dropOffBy': _ymd(14), 'bookingId': null, 'bookingAt': null},
          {..._submission(13, 'auto_approved', ai: 'glass', qty: 1), 'pointsHeld': 40, 'dropOffBy': _ymd(10), 'bookingId': 1, 'bookingAt': '${_ymd(3)} 14:30'},
          _submission(11, 'approved'),
          _submission(10, 'pending_review', ai: 'paper', qty: 1),
          _submission(9, 'rejected', ai: null),
          _submission(8, 'approved', ai: 'metal', qty: 3)
        ],
        'page': 1,
        'limit': 20
      };
    }
    if (p == '/me/points') {
      return {
        'balance': 1240,
        'transactions': [
          {'type': 'earn', 'amount': 20, 'balanceAfter': 1240, 'note': '2 x plastic confirmed by administrator', 'createdAt': _ago(2)},
          {'type': 'redeem', 'amount': -400, 'balanceAfter': 1220, 'note': 'Redeemed: Canvas Tote Bag', 'createdAt': _ago(30)},
          {'type': 'earn', 'amount': 60, 'balanceAfter': 1620, 'note': '3 x metal confirmed by administrator', 'createdAt': _ago(80)},
          {'type': 'adjustment', 'amount': 25, 'balanceAfter': 1560, 'note': 'Contest prize', 'createdAt': _ago(200)}
        ]
      };
    }
    if (p == '/me/notifications') {
      return {
        'unreadCount': 12,
        'page': 1,
        'limit': 50,
        'items': [
          {'id': 1, 'type': 'points_earned', 'title': 'Points earned', 'body': '2 x Plastic confirmed. You earned 20 points. Keep it up!', 'relatedType': 'history', 'relatedId': null, 'isRead': false, 'createdAt': _ago(1)},
          {'id': 2, 'type': 'system', 'title': 'Voucher expires soon', 'body': 'Your Tote Bag voucher expires in 3 days.', 'relatedType': 'vouchers', 'relatedId': null, 'isRead': false, 'createdAt': _ago(3)},
          {'id': 3, 'type': 'new_follower', 'title': 'New follower', 'body': 'Aisha Rahman started following you.', 'relatedType': 'user', 'relatedId': 2, 'isRead': true, 'createdAt': _ago(26)},
          {'id': 4, 'type': 'review_result', 'title': 'Photo not accepted', 'body': 'Your photo #52 was not accepted: blurry.', 'relatedType': 'history', 'relatedId': null, 'isRead': true, 'createdAt': _ago(50)}
        ]
      };
    }
    if (p == '/me/notification-preferences') return {'preferences': {'reminders': true, 'community': false, 'announcements': true}};
    if (p == '/me/redemptions') {
      return {
        'items': [
          {'id': 3, 'rewardName': 'Canvas Tote Bag', 'imageUrl': photoUrl, 'pointsSpent': 400, 'voucherCode': 'ECO-7KQ2-M4XP', 'status': 'issued', 'redeemedAt': _ago(30), 'expiresAt': DateTime.now().add(const Duration(days: 3)).toUtc().toIso8601String()},
          {'id': 2, 'rewardName': 'Eco Voucher (Small)', 'imageUrl': null, 'pointsSpent': 200, 'voucherCode': 'ECO-A9D3-ZZ21', 'status': 'issued', 'redeemedAt': _ago(300), 'expiresAt': DateTime.now().add(const Duration(days: 20)).toUtc().toIso8601String()},
          {'id': 1, 'rewardName': 'Plant Seed Kit', 'imageUrl': null, 'pointsSpent': 300, 'voucherCode': 'ECO-55LM-QW8T', 'status': 'used', 'redeemedAt': _ago(900), 'expiresAt': _ago(10)}
        ]
      };
    }
    if (p == '/rewards') {
      return {
        'balance': 1240,
        'rewards': [
          {'id': 1, 'name': 'Eco Voucher (Small)', 'description': 'Simulated discount voucher', 'imageUrl': photoUrl, 'pointCost': 200, 'stockQuantity': 50, 'inStock': true},
          {'id': 2, 'name': 'Canvas Tote Bag', 'description': 'Simulated physical reward', 'imageUrl': null, 'pointCost': 400, 'stockQuantity': 20, 'inStock': true},
          {'id': 3, 'name': 'Reusable Water Bottle', 'description': 'Simulated physical reward', 'imageUrl': photoUrl, 'pointCost': 1400, 'stockQuantity': 15, 'inStock': true},
          {'id': 4, 'name': 'Plant Seed Kit', 'description': 'Simulated physical reward', 'imageUrl': null, 'pointCost': 300, 'stockQuantity': 0, 'inStock': false}
        ]
      };
    }
    if (p == '/guide') {
      return {
        'categories': [
          {'id': 1, 'name': 'plastic', 'pointsPerUnit': 10, 'description': 'Bottles, containers and packaging.', 'tips': ['Rinse bottles and remove caps', 'Flatten to save space']},
          {'id': 2, 'name': 'paper', 'pointsPerUnit': 5, 'description': 'Paper and cardboard.', 'tips': ['Keep it dry']},
          {'id': 3, 'name': 'glass', 'pointsPerUnit': 15, 'description': 'Bottles and jars.', 'tips': []},
          {'id': 4, 'name': 'metal', 'pointsPerUnit': 20, 'description': 'Cans and tins.', 'tips': []}
        ],
        'generalTips': ['Sort at home before you head out']
      };
    }

    // ---------------- community
    if (p == '/admin/locations/search') {
      return {
        'places': [
          {'name': 'Mid Valley Megamall', 'address': 'Mid Valley Megamall, Lingkaran Syed Putra, Mid Valley City', 'area': 'Kuala Lumpur', 'latitude': 3.117655, 'longitude': 101.677374},
          {'name': 'The Gardens Mall', 'address': 'The Gardens Mall, Lingkaran Syed Putra, Mid Valley City', 'area': 'Kuala Lumpur', 'latitude': 3.118, 'longitude': 101.6762}
        ]
      };
    }
    // ---------------- chat assistant
    if (p == '/chat/options') {
      return {
        'options': [
          {'id': 'points', 'label': 'How do points work?'},
          {'id': 'recycle', 'label': 'What can I recycle?'},
          {'id': 'dropoff', 'label': 'Nearest drop-off'},
          {'id': 'photo', 'label': 'Why was my photo rejected?'},
          {'id': 'schedule', 'label': 'How do I book a drop-off?'},
          {'id': 'voucher', 'label': 'How do I redeem a reward?'},
        ]
      };
    }
    if (p == '/chat/option') {
      return {
        'reply': 'You earn points for every recyclable item:\n- Plastic: 10 points for each item\n- Paper: 5 points for each item\n- Glass: 15 points for each item\n\nA clear photo is approved automatically and its points are held until a branch confirms your drop-off (within 14 days).'
      };
    }
    if (p == '/chat/message') {
      return {'reply': 'Yes, plastic bottles can be recycled. Rinse them first and take the cap off if you can.', 'remaining': 28};
    }
    if (p == '/admin/assistant') {
      return {
        'faqs': [
          {'id': 1, 'question': 'How do I use my voucher at the shop?', 'answer': 'Open Rewards, then My vouchers, and show the code to the staff.', 'keywords': ['voucher', 'redeem', 'baucar'], 'isActive': true, 'updatedAt': _ago(20)},
          {'id': 2, 'question': 'Can I recycle dirty containers?', 'answer': 'Rinse them first.', 'keywords': ['dirty', 'clean', 'kotor'], 'isActive': true, 'updatedAt': _ago(44)},
          {'id': 3, 'question': 'What happens if I miss a drop-off?', 'answer': 'You can book again before the deadline.', 'keywords': ['missed', 'booking', 'tempahan'], 'isActive': true, 'updatedAt': _ago(68)},
          {'id': 4, 'question': 'Where do I take old batteries?', 'answer': 'To an e-waste point.', 'keywords': ['battery', 'ewaste', '电池'], 'isActive': false, 'updatedAt': _ago(120)},
        ],
        'stats': {'questionsToday': 42, 'helpful': 18, 'notHelpful': 3},
        'comments': [
          {'comment': 'The pizza box answer was wrong', 'createdAt': _ago(2)},
          {'comment': 'It did not know my branch hours', 'createdAt': _ago(5)},
        ],
      };
    }
    // ---------------- drop-off bookings
    if (p == '/schedules/slots') {
      final day = q['date'] ?? _ymd(0);
      final slots = <Map<String, dynamic>>[];
      for (var m = 600; m + 30 <= 1320; m += 30) {
        final t = '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
        final full = m == 840 || m == 960;
        final past = day == _ymd(0) && m <= 12 * 60;
        slots.add({'time': t, 'left': full ? 0 : 5 - (m % 3), 'full': full, 'past': past, 'available': !full && !past});
      }
      return {'location': {'id': 1, 'name': 'Suria KLCC', 'hours': '10:00 - 22:00'}, 'date': day, 'slots': slots};
    }
    if (p == '/schedules/mine') {
      return {'bookings': [_booking(1, 'scheduled', 'Ben Tan', 'ben@example.com', 'Plastic', 2, 120, _ymd(3), '14:30', 'Suria KLCC')]};
    }
    if (p == '/schedules') return {'booking': _booking(1, 'scheduled', 'Ben Tan', 'ben@example.com', 'Plastic', 2, 120, _ymd(3), '14:30', 'Suria KLCC')};
    if (p == '/admin/schedules') {
      final status = q['status'] ?? 'upcoming';
      final all = [
        _booking(1, 'scheduled', 'Ben Tan', 'ben@example.com', 'Plastic', 2, 120, _ymd(3), '14:30', 'Suria KLCC'),
        _booking(2, 'scheduled', 'Aisha Rahman', 'aisha@example.com', 'Ewaste', 1, 200, _ymd(3), '15:00', 'Mid Valley Megamall'),
        _booking(3, 'completed', 'Wei Jie Lim', 'weijie@example.com', 'Paper', 3, 90, _ymd(-1), '10:30', '1 Utama Shopping Centre'),
        _booking(4, 'missed', 'Priya Nair', 'priya@example.com', 'Glass', 2, 80, _ymd(-2), '16:00', 'Gurney Plaza'),
        _booking(5, 'cancelled', 'Daniel Wong', 'daniel@example.com', 'Metal', 1, 60, _ymd(-1), '11:00', 'Suria KLCC'),
        _booking(6, 'scheduled', 'Mei Ling Tan', 'meiling@example.com', 'Paper', 2, 60, _ymd(3), '16:00', 'Suria KLCC'),
        _booking(7, 'completed', 'Hakim Yusof', 'hakim@example.com', 'Glass', 1, 40, _ymd(-1), '12:30', 'Suria KLCC'),
      ];
      final mine = branch ? all.where((b) => b['location']['name'] == 'Suria KLCC') : all;
      final want = status == 'today' ? 'none' : status == 'upcoming' ? 'scheduled' : status;
      return {
        'items': [for (final b in mine) if (b['status'] == want) b],
        'counts': branch ? {'today': 3, 'upcoming': 5, 'completed': 12, 'missed': 1} : {'today': 4, 'upcoming': 9, 'completed': 31, 'missed': 3},
      };
    }
    if (p == '/admin/my-branch') {
      return {
        'location': {'id': 1, 'name': 'Suria KLCC', 'address': 'Kuala Lumpur City Centre, Kuala Lumpur', 'area': 'Kuala Lumpur', 'hours': '10:00 - 22:00, every day', 'accepts': ['plastic', 'paper', 'glass'], 'note': 'Next to the Customer Service counter'}
      };
    }
    if (p == '/locations' || p == '/admin/locations') {
      Map<String, dynamic> l(int id, String n, String addr, String area, double lat, double lng, List<String> a, double? km, {bool open = true, bool on = true}) => {
            'id': id, 'name': n, 'address': addr, 'area': area, 'latitude': lat, 'longitude': lng,
            'hours': '10:00 - 22:00', 'accepts': a, 'note': id == 1 ? 'Next to the Customer Service counter' : null,
            'isActive': on, 'isOpen': open, 'distanceKm': km,
          };
      final admin = p.startsWith('/admin');
      return {
        (admin ? 'locations' : 'locations'): [
          l(1, 'Suria KLCC', 'Kuala Lumpur City Centre, Kuala Lumpur', 'Kuala Lumpur', 3.1579, 101.7116, ['plastic', 'paper', 'glass'], admin ? null : 1.2),
          l(2, 'Mid Valley Megamall', 'Lingkaran Syed Putra, Kuala Lumpur', 'Kuala Lumpur', 3.1180, 101.6770, ['ewaste', 'metal'], admin ? null : 4.8),
          l(3, '1 Utama Shopping Centre', 'Bandar Utama, Petaling Jaya', 'Petaling Jaya', 3.1503, 101.6150, ['plastic', 'paper', 'metal', 'glass'], admin ? null : 9.6, open: false),
          l(4, 'Gurney Plaza', 'Persiaran Gurney, George Town', 'Penang', 5.4375, 100.3092, ['plastic', 'glass'], admin ? null : 350),
          if (admin) l(5, 'The Spring', 'Jalan Simpang Tiga, Kuching', 'Kuching', 1.5560, 110.3440, ['paper'], null, open: false, on: false),
        ]
      };
    }
    if (p == '/community/trending') {
      return {
        'hashtags': [for (final t in ['#plastic', '#tips', '#glass', '#ewaste', '#compost', '#sunday']) {'tag': t, 'posts': 3}]
      };
    }
    if (p == '/community/posts') return {'items': _posts, 'hasMore': false, 'nextBefore': null};
    final postMatch = RegExp(r'^/community/posts/(\d+)$').firstMatch(p);
    if (postMatch != null) {
      return {'post': _posts.firstWhere((x) => x['id'] == int.parse(postMatch.group(1)!), orElse: () => _posts.first)};
    }
    if (RegExp(r'^/community/posts/\d+/comments$').hasMatch(p)) {
      return {
        'total': 3,
        'comments': [
          _comment(1, 'Ben Tan', 'Great find, thanks for sharing!', own: true, likes: 2, liked: true, replies: [_comment(2, 'Aisha Rahman', 'Glad it helps!', replyTo: 'Ben Tan')]),
          _comment(3, 'Eva Kumar', 'Is it open on Sundays?')
        ]
      };
    }
    final profile = RegExp(r'^/community/users/(\d+)$').firstMatch(p);
    if (profile != null) {
      final id = int.parse(profile.group(1)!);
      final me = id == 4;
      return {
        'profile': {
          'id': id,
          'name': me ? 'Ben Tan' : 'Aisha Rahman',
          'email': me ? 'ben@example.com' : null,
          'avatarUrl': null,
          'bio': me ? 'Recycling one bottle at a time.' : 'Zero waste curious. Sorting since 2024.',
          'location': 'Kuala Lumpur',
          'gender': me ? 'male' : null,
          'age': me ? 24 : null,
          'postsCount': 38,
          'followersCount': 124,
          'followingCount': 87,
          'isMe': me,
          'isFollowing': false,
          'followsYou': true,
          'createdAt': _ago(2000)
        }
      };
    }
    if (RegExp(r'^/community/users/\d+/posts$').hasMatch(p)) return {'items': _posts, 'hasMore': false, 'nextBefore': null};
    if (RegExp(r'^/community/users/\d+/(followers|following)$').hasMatch(p) || p == '/community/users') {
      return {'items': [_person(2, 'Aisha Rahman', true, true), _person(3, 'Daniel Wong', false, false), _person(5, 'Eva Kumar', false, true), _person(6, 'Grace Lee', true, false)]};
    }
    if (p == '/community/leaderboard') {
      Map<String, dynamic> r(int rank, int id, String n, int pts) => {'rank': rank, 'id': id, 'name': n, 'avatarUrl': null, 'points': pts, 'isMe': id == 4};
      return {
        'period': q['period'] ?? 'week',
        'items': [r(1, 2, 'Aisha Rahman', 410), r(2, 5, 'Eva Kumar', 320), r(3, 4, 'Ben Tan', 280), r(4, 3, 'Daniel Wong', 255), r(5, 6, 'Grace Lee', 210), r(6, 7, 'Farid Ismail', 190)],
        'me': {'points': 280, 'rank': 3}
      };
    }
    if (p == '/community/blocked') {
      return {'items': [{'id': 3, 'name': 'Daniel Wong', 'avatarUrl': null}, {'id': 7, 'name': 'Farid Ismail', 'avatarUrl': null}]};
    }

    // ---------------- admin
    if (p == '/admin/stats') {
      return {
        'pendingReviews': 7,
        'totalUsers': 248,
        'submissionsToday': 31,
        'totalSubmissions': 1204,
        'pointsIssued': 18450,
        'byCategory': [
          {'category': 'plastic', 'items': 184},
          {'category': 'paper', 'items': 120},
          {'category': 'glass', 'items': 90},
          {'category': 'metal', 'items': 66},
          {'category': 'ewaste', 'items': 36}
        ]
      };
    }
    if (p == '/admin/categories') {
      return {
        'categories': [
          {'name': 'plastic', 'pointsPerUnit': 10, 'requiresReview': true},
          {'name': 'paper', 'pointsPerUnit': 5, 'requiresReview': true},
          {'name': 'glass', 'pointsPerUnit': 15, 'requiresReview': true},
          {'name': 'metal', 'pointsPerUnit': 20, 'requiresReview': true}
        ]
      };
    }
    if (p == '/admin/submissions') {
      return {
        'items': [
          _submission(57, 'pending_review'),
          _submission(58, 'pending_review', ai: 'paper', qty: 1, low: true),
          _submission(59, 'approved', ai: 'metal', qty: 3),
          _submission(60, 'rejected', ai: null, auto: true)
        ],
        'page': 1,
        'limit': 50,
        'total': 4,
        'confidenceThreshold': 0.8
      };
    }
    if (RegExp(r'^/admin/submissions/\d+$').hasMatch(p)) return {'submission': _submission(57, 'pending_review')};
    if (p == '/admin/rewards') {
      Map<String, dynamic> r(int id, String n, int cost, int stock, int red, bool on, bool img) =>
          {'id': id, 'name': n, 'description': 'Simulated reward', 'pointCost': cost, 'stockQuantity': stock, 'isActive': on, 'redeemed': red, 'imageUrl': img ? photoUrl : null};
      return {
        'rewards': [
          r(1, 'Eco Voucher (Small)', 200, 50, 12, true, true),
          r(2, 'Eco Voucher (Large)', 500, 30, 7, true, false),
          r(3, 'Reusable Bottle', 800, 15, 9, true, true),
          r(4, 'Canvas Tote Bag', 400, 20, 14, false, false)
        ]
      };
    }
    if (RegExp(r'^/admin/vouchers/').hasMatch(p)) {
      return {
        'voucher': {
          'id': 3,
          'voucherCode': 'ECO-7KQ2-M4XP',
          'rewardName': 'Canvas Tote Bag',
          'imageUrl': null,
          'pointsSpent': 400,
          'status': 'issued',
          'redeemedAt': _ago(30),
          'expiresAt': _ago(-72),
          'userName': 'Ben Tan',
          'userEmail': 'ben@example.com'
        }
      };
    }
    if (p == '/admin/users') {
      return {
        'items': [_user(4, 'Ben Tan', 1240, true), _user(5, 'Eva Kumar', 860, true, warns: 1), _user(3, 'Daniel Wong', 120, false, warns: 3), _user(2, 'Aisha Rahman', 2310, true)],
        'page': 1,
        'limit': 20,
        'total': 4
      };
    }
    if (RegExp(r'^/admin/users/\d+$').hasMatch(p)) {
      return {
        'user': _user(4, 'Ben Tan', 1240, true, warns: 1),
        'transactions': [
          {'type': 'earn', 'amount': 20, 'balanceAfter': 1240, 'note': '2 x plastic confirmed', 'createdAt': _ago(2)},
          {'type': 'redeem', 'amount': -400, 'balanceAfter': 1220, 'note': 'Redeemed: Tote Bag', 'createdAt': _ago(30)}
        ],
        'warnings': [{'id': 1, 'reason': 'Please keep comments friendly', 'createdAt': _ago(100), 'adminName': 'Admin'}]
      };
    }
    if (p == '/admin/community/posts') {
      return {
        'items': [
          {'id': 1, 'content': 'Sorted two weeks of plastic today! The bottle bank is open late.', 'imageUrl': photoUrl, 'status': 'visible', 'hiddenReason': null, 'createdAt': _ago(3), 'commentCount': 6, 'reportCount': 0, 'author': _author(2, 'Aisha Rahman')},
          {'id': 2, 'content': 'Selling old electronics, message me for a cheap deal!!', 'imageUrl': null, 'status': 'hidden', 'hiddenReason': 'Spam', 'createdAt': _ago(30), 'commentCount': 1, 'reportCount': 3, 'author': _author(3, 'Daniel Wong')}
        ],
        'page': 1,
        'limit': 20,
        'total': 2
      };
    }
    if (RegExp(r'^/admin/community/posts/\d+/comments$').hasMatch(p)) {
      Map<String, dynamic> c(int id, String n, String t, String st, String? reason) =>
          {'id': id, 'parentId': null, 'content': t, 'status': st, 'hiddenReason': reason, 'createdAt': _ago(id), 'replyToName': null, 'author': {..._author(id + 1, n), 'isActive': true}};
      return {
        'post': {'id': 1, 'content': 'Sorted two weeks of plastic today!', 'status': 'visible', 'author': _author(2, 'Aisha Rahman')},
        'comments': [c(1, 'Ben Tan', 'Great find, thanks for sharing!', 'visible', null), c(2, 'Daniel Wong', 'Buy cheap stuff here!!! click the link', 'hidden', 'Spam')]
      };
    }
    if (p == '/admin/reports') {
      return {
        'items': [
          {'id': 1, 'targetType': 'post', 'targetId': 2, 'reason': 'Spam', 'status': 'open', 'note': null, 'createdAt': _ago(2), 'handledAt': null, 'reporterName': 'Ben Tan', 'preview': 'Selling old electronics, message me for a cheap deal!!', 'contentStatus': 'visible', 'owner': {'id': 3, 'name': 'Daniel Wong'}, 'reportCount': 3},
          {'id': 2, 'targetType': 'comment', 'targetId': 5, 'reason': 'Harassment or bullying', 'status': 'open', 'note': null, 'createdAt': _ago(6), 'handledAt': null, 'reporterName': 'Eva Kumar', 'preview': 'You people are all idiots', 'contentStatus': 'visible', 'owner': {'id': 7, 'name': 'Farid Ismail'}, 'reportCount': 1},
          {'id': 3, 'targetType': 'user', 'targetId': 3, 'reason': 'Inappropriate content', 'status': 'open', 'note': null, 'createdAt': _ago(9), 'handledAt': null, 'reporterName': 'Grace Lee', 'preview': null, 'contentStatus': null, 'owner': {'id': 3, 'name': 'Daniel Wong'}, 'reportCount': 2}
        ],
        'page': 1,
        'limit': 50,
        'total': 3
      };
    }
    if (p == '/admin/analytics') {
      return {
        'period': 'week',
        'offset': 0,
        'label': '3 Nov - 9 Nov 2026',
        'isCurrent': true,
        'start': '2026-11-03',
        'end': '2026-11-09',
        'days': 7,
        'summary': {
          'submissions': 214,
          'approved': 176,
          'autoRejected': 12,
          'adminRejected': 14,
          'waiting': 12,
          'approvalRate': 0.87,
          'autoRejectRate': 0.06,
          'itemsRecycled': 420,
          'pointsIssued': 3600,
          'activeResidents': 96,
          'newResidents': 14,
          'avgReviewHours': 3.5
        },
        'daily': [
          for (var i = 0; i < 7; i++) {'day': '2026-11-0${3 + i}', 'total': [22, 31, 28, 40, 36, 30, 27][i], 'approved': 18 + i, 'rejected': 3, 'waiting': 1}
        ],
        'byCategory': [
          {'category': 'plastic', 'items': 184, 'submissions': 90},
          {'category': 'paper', 'items': 120, 'submissions': 60},
          {'category': 'glass', 'items': 90, 'submissions': 40}
        ],
        'aiAgreement': {'approved': 176, 'agreed': 160, 'rate': 0.91, 'avgConfidenceAgreed': 0.93, 'avgConfidenceCorrected': 0.78},
        'topResidents': [
          {'id': 2, 'name': 'Aisha Rahman', 'avatarUrl': null, 'submissions': 30, 'approved': 28, 'points': 410},
          {'id': 5, 'name': 'Eva Kumar', 'avatarUrl': null, 'submissions': 24, 'approved': 22, 'points': 320}
        ],
        'redemptions': {
          'count': 23,
          'pointsSpent': 6400,
          'topRewards': [
            {'name': 'Eco Voucher (Small)', 'count': 12, 'points': 2400},
            {'name': 'Tote Bag', 'count': 8, 'points': 3200}
          ]
        },
        'gemini': {'attempts': 230, 'failedAttempts': 6, 'avgLatencyMs': 2400}
      };
    }
    if (p == '/admin/motivation') {
      Map<String, dynamic> m(int id, String k, String t, bool on) => {'id': id, 'kind': k, 'message': t, 'isActive': on};
      return {
        'messages': [
          m(1, 'points_earned', 'Great job! Every item you recycle makes a difference.', true),
          m(2, 'points_earned', 'Keep it up! Small habits add up.', true),
          m(3, 'review_result', 'Do not give up! Try a brighter photo.', true),
          m(4, 'redemption', 'Enjoy your reward!', false),
          m(5, 'daily', 'One bottle, one can, one step closer.', true)
        ]
      };
    }
    if (p == '/admin/tips') {
      return {
        'tips': [
          {'id': 1, 'categoryId': 1, 'category': 'plastic', 'text': 'Rinse bottles before recycling', 'isActive': true},
          {'id': 2, 'categoryId': 2, 'category': 'paper', 'text': 'Flatten cardboard to save space', 'isActive': true},
          {'id': 3, 'categoryId': null, 'category': null, 'text': 'Never put batteries in the bin', 'isActive': false}
        ]
      };
    }
    if (p == '/admin/audit') {
      Map<String, dynamic> e(int id, String a, String tt, int? tid, Map<String, dynamic> d, {bool system = false}) => {
            'id': id,
            'action': a,
            'targetType': tt,
            'targetId': tid,
            'details': d,
            'createdAt': _ago(id),
            'actor': system ? null : {'id': 1, 'name': 'Admin', 'email': 'admin@ecosnap.com'}
          };
      return {
        'items': [
          e(1, 'approve_submission', 'submission', 57, {'category': 'plastic', 'quantity': 2, 'points': 20}),
          e(2, 'adjust_points', 'user', 4, {'amount': 25, 'reason': 'contest prize'}),
          e(3, 'reject_submission', 'submission', 55, {'reason': 'blurry photo'}, system: true),
          e(4, 'hide_comment', 'comment', 31, {'reason': 'spam'}),
          e(5, 'send_announcement', 'announcement', null, {'title': 'Collection day changed', 'recipients': 248})
        ],
        'actions': ['adjust_points', 'approve_submission', 'hide_comment', 'reject_submission', 'send_announcement'],
        'page': 1,
        'limit': 30,
        'total': 5
      };
    }
    if (p == '/admin/admins') {
      Map<String, dynamic> a(int id, String n, String role, bool on) => {
            'id': id,
            'name': n,
            'email': '${n.split(' ').first.toLowerCase()}@ecosnap.com',
            'adminRole': role,
            'permissions': <String>[],
            'isActive': on,
            'lastLoginAt': _ago(4),
            'createdAt': _ago(2000)
          };
      return {'admins': [a(1, 'Admin', 'super', true), a(2, 'Sam Reviewer', 'reviewer', true), a(3, 'Mia Moderator', 'moderator', true), a(9, 'Old Admin', 'reviewer', false), {...a(10, 'Suria KLCC branch', 'branch_manager', true), 'username': 'suria.klcc', 'branch': {'id': 1, 'name': 'Suria KLCC'}}]};
    }
    return {};
  }

  @override
  Future<Map<String, dynamic>> get(String path) async => _route(path);

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async => _route(path);

  @override
  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async => _route(path);

  @override
  Future<Map<String, dynamic>> delete(String path) async => {};

  @override
  Future<Map<String, dynamic>> uploadFile(String path,
          {required String field,
          required List<int> bytes,
          required String filename,
          required MediaType contentType,
          Map<String, String> fields = const {},
          String method = 'POST'}) async =>
      {};

  @override
  Future<Uint8List> getBytes(String path) async => base64Decode(_photoB64);
}
