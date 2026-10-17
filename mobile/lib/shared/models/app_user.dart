class AppUser {
  final int id;
  final String name;
  final String email;
  final String role;
  final int pointsBalance;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.pointsBalance,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
        pointsBalance: j['pointsBalance'] as int,
      );

  bool get isAdmin => role == 'admin';
}