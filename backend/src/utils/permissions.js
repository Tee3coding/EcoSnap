// What each administrator level may open. Residents have none.
// super     - everything, including managing other administrators
// reviewer  - photo reviews, rewards and vouchers, analytics, exports
// moderator - residents, community moderation and reports
export const ALL_PERMISSIONS = [
  'review', 'rewards', 'analytics', 'users', 'community', 'messages', 'audit', 'admins', 'export', 'locations',
  'schedules', 'dashboard',
];

const BY_ROLE = {
  super: ALL_PERMISSIONS,
  reviewer: ['dashboard', 'review', 'rewards', 'analytics', 'export', 'locations'],
  moderator: ['dashboard', 'users', 'community'],
  // the bookings and details of one drop-off location only (also enforced on every request).
  // 'branch' (the My branch page) belongs to this level alone; there is no dashboard for it.
  branch_manager: ['schedules', 'branch'],
};

export const ADMIN_ROLES = Object.keys(BY_ROLE);

// An administrator with no level set (older data) is treated as a super administrator
export const permissionsFor = (adminRole) => BY_ROLE[adminRole ?? 'super'] ?? [];
