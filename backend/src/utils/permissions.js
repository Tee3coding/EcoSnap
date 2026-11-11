// What each administrator level may open. Residents have none.
// super     - everything, including managing other administrators
// reviewer  - photo reviews, rewards and vouchers, analytics, exports
// moderator - residents, community moderation and reports
export const ALL_PERMISSIONS = [
  'review', 'rewards', 'analytics', 'users', 'community', 'messages', 'audit', 'admins', 'export', 'locations',
];

const BY_ROLE = {
  super: ALL_PERMISSIONS,
  reviewer: ['review', 'rewards', 'analytics', 'export', 'locations'],
  moderator: ['users', 'community'],
};

export const ADMIN_ROLES = Object.keys(BY_ROLE);

// An administrator with no level set (older data) is treated as a super administrator
export const permissionsFor = (adminRole) => BY_ROLE[adminRole ?? 'super'] ?? [];
