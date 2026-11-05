class AppUser {
  final int id;
  final String name;
  final String email;
  final String role;
  final int pointsBalance;
  final String? adminRole; // administrators only: super, reviewer or moderator
  final List<String> permissions; // administrators only: which admin tabs they may open

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.pointsBalance,
    this.adminRole,
    this.permissions = const [],
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
        pointsBalance: j['pointsBalance'] as int,
        adminRole: j['adminRole'] as String?,
        permissions: ((j['permissions'] as List?) ?? const []).cast<String>(),
      );

  bool get isAdmin => role == 'admin';
  bool can(String permission) => permissions.contains(permission);
}
