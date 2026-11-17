export const ALL_PERMISSIONS = [
  'review', 'rewards', 'analytics', 'users', 'community', 'messages', 'audit', 'admins', 'export', 'locations',
  'schedules', 'dashboard',
];

const BY_ROLE = {
  super: ALL_PERMISSIONS,
  reviewer: ['dashboard', 'review', 'rewards', 'analytics', 'export', 'locations'],
  moderator: ['dashboard', 'users', 'community'],
  branch_manager: ['schedules', 'branch'],
};

export const ADMIN_ROLES = Object.keys(BY_ROLE);

export const permissionsFor = (adminRole) => BY_ROLE[adminRole ?? 'super'] ?? [];
