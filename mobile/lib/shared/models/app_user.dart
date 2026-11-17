class AppUser {
  final int id;
  final String name;
  final String email;
  final String role;
  final int pointsBalance;
  final String? adminRole; // administrators only: super, reviewer or moderator
  final List<String> permissions; // administrators only: which admin tabs they may open
  final String? username; // branch managers sign in with this
  final int? branchId; // branch managers only: the one drop-off location they manage
  final String? branchName;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.pointsBalance,
    this.adminRole,
    this.permissions = const [],
    this.username,
    this.branchId,
    this.branchName,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
        pointsBalance: j['pointsBalance'] as int,
        adminRole: j['adminRole'] as String?,
        permissions: ((j['permissions'] as List?) ?? const []).cast<String>(),
        username: j['username'] as String?,
        branchId: (j['branch']?['id'] as num?)?.toInt(),
        branchName: j['branch']?['name'] as String?,
      );

  bool get isAdmin => role == 'admin';
  bool get isBranchManager => adminRole == 'branch_manager';
  bool can(String permission) => permissions.contains(permission);
}
