import { jest } from '@jest/globals';
import { createFakeDb } from '../helpers/fakeDb.js';

const db = createFakeDb();
const sendMail = jest.fn(async () => {});

jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));
jest.unstable_mockModule('../../src/utils/mailer.js', () => ({ sendMail }));

const { updateAdmin } = await import('../../src/services/adminAccounts.service.js');
const { requestPasswordReset, resetPassword, register, verifyEmail, login, NOT_VERIFIED } = await import('../../src/services/auth.service.js');
const { default: bcrypt } = await import('bcryptjs');
const { notifyMany, updatePreferences, getPreferences } = await import('../../src/services/notification.service.js');

beforeEach(() => {
  db.calls.length = 0;
  jest.clearAllMocks();
});

describe('administrator accounts', () => {
  const target = (over = {}) => [/WHERE user_id = \? AND role = 'admin'/, [{
    user_id: 2, name: 'Sam', email: 's@x.com', admin_role: 'super', is_active: 1, ...over }]];

  test('you cannot change your own account', async () => {
    db.setRules([]);
    await expect(updateAdmin(1, 1, { isActive: false })).rejects.toMatchObject({ status: 400 });
  });

  test('the last active super administrator cannot be demoted or switched off', async () => {
    db.setRules([target(), [/COUNT\(\*\) AS n/, [{ n: 0 }]]]);
    await expect(updateAdmin(1, 2, { adminRole: 'reviewer' })).rejects.toMatchObject({ status: 409 });
    await expect(updateAdmin(1, 2, { isActive: false })).rejects.toMatchObject({ status: 409 });
    expect(db.ran('UPDATE users SET')).toBe(false);
  });

  test('a super administrator can be demoted when another one remains', async () => {
    db.setRules([
      target(),
      [/COUNT\(\*\) AS n/, [{ n: 1 }]],
      [/FROM users WHERE user_id = \?/, [{ user_id: 2, name: 'Sam', email: 's@x.com', admin_role: 'moderator', is_active: 1 }]],
    ]);
    await updateAdmin(1, 2, { adminRole: 'moderator' });
    expect(db.paramsOf('UPDATE users SET admin_role')).toEqual(['moderator', 2]);
    expect(db.paramsOf('INSERT INTO audit_logs')[1]).toBe('update_admin'); // recorded in the audit log
  });

  test('an unknown level or administrator is refused', async () => {
    db.setRules([[/WHERE user_id = \? AND role = 'admin'/, []]]);
    await expect(updateAdmin(1, 9, { adminRole: 'root' })).rejects.toMatchObject({ status: 400 });
    await expect(updateAdmin(1, 9, { adminRole: 'reviewer' })).rejects.toMatchObject({ status: 404 });
  });
});

describe('password reset', () => {
  let storedHash;
  const rules = (attempts = 0) => [
    [/SELECT user_id, name, is_active FROM users/, [{ user_id: 4, name: 'Ben', is_active: 1 }]],
    [/SELECT user_id FROM users WHERE email/, [{ user_id: 4 }]],
    [/INSERT INTO password_resets/, (p) => { storedHash = p[1]; return { insertId: 1 }; }],
    [/FROM password_resets/, () => [{ reset_id: 1, code_hash: storedHash, attempts }]],
  ];

  async function issueCode() {
    db.setRules(rules());
    await requestPasswordReset('ben@example.com');
    return sendMail.mock.calls[0][0].text.match(/code is (\d{6})/)[1];
  }

  test('emails a 6-digit code and stores only its hash', async () => {
    const code = await issueCode();
    expect(code).toMatch(/^\d{6}$/);
    expect(storedHash).toMatch(/^[0-9a-f]{64}$/);
    expect(storedHash).not.toContain(code);
    expect(sendMail.mock.calls[0][0].to).toBe('ben@example.com');
  });

  test('sends nothing for an unknown email (and does not say so)', async () => {
    db.setRules([[/SELECT user_id, name, is_active FROM users/, []]]);
    await expect(requestPasswordReset('ghost@example.com')).resolves.toBeUndefined();
    expect(sendMail).not.toHaveBeenCalled();
  });

  test('the right code changes the password and uses the code up', async () => {
    const code = await issueCode();
    db.calls.length = 0;
    await resetPassword({ email: 'ben@example.com', code, newPassword: 'Newpassword1' });
    expect(db.paramsOf('UPDATE users SET password_hash')[0]).toMatch(/^\$2[aby]\$/); // a bcrypt hash
    expect(db.ran('UPDATE password_resets SET used = 1')).toBe(true);
  });

  test('a wrong code is refused, counted, and the password stays', async () => {
    await issueCode();
    db.calls.length = 0;
    await expect(resetPassword({ email: 'ben@example.com', code: '000000', newPassword: 'Newpassword1' }))
      .rejects.toMatchObject({ status: 400 });
    expect(db.ran('attempts = attempts + 1')).toBe(true);
    expect(db.ran('UPDATE users SET password_hash')).toBe(false);
  });

  test('after 5 wrong tries even the right code is refused', async () => {
    const code = await issueCode();
    db.setRules(rules(5));
    await expect(resetPassword({ email: 'ben@example.com', code, newPassword: 'Newpassword1' }))
      .rejects.toMatchObject({ status: 429 });
  });

  test('an expired or used code (none found) is refused', async () => {
    db.setRules([[/SELECT user_id FROM users WHERE email/, [{ user_id: 4 }]], [/FROM password_resets/, []]]);
    await expect(resetPassword({ email: 'ben@example.com', code: '123456', newPassword: 'Newpassword1' }))
      .rejects.toMatchObject({ status: 400 });
  });
});

describe('email verification', () => {
  let storedHash;
  const rules = (over = {}) => [
    [/SELECT user_id, email_verified FROM users/, over.existing ?? []],
    [/INSERT INTO users/, { insertId: 9 }],
    [/INSERT INTO email_verifications/, (p) => { storedHash = p[1]; return { insertId: 1 }; }],
    [/SELECT \* FROM users WHERE email = \? AND email_verified = 0/, over.pending ?? [{ user_id: 9, name: 'Mei', email: 'mei@example.com', role: 'user', points_balance: 0 }]],
    [/FROM email_verifications/, () => [{ verification_id: 1, code_hash: storedHash, attempts: over.attempts ?? 0 }]],
  ];

  async function registerMei() {
    db.setRules(rules());
    const res = await register({ name: 'Mei', email: 'mei@example.com', password: 'Password123' });
    return { res, code: sendMail.mock.calls[0][0].text.match(/code is (\d{6})/)[1] };
  }

  test('registering creates a locked account, emails a code and gives no token', async () => {
    const { res, code } = await registerMei();
    expect(res).toEqual({ needsVerification: true, email: 'mei@example.com' });
    expect(res.token).toBeUndefined();
    expect(db.paramsOf('INSERT INTO users')).toContain('mei@example.com');
    expect(storedHash).toMatch(/^[0-9a-f]{64}$/);
    expect(storedHash).not.toContain(code);
    expect(sendMail.mock.calls[0][0].to).toBe('mei@example.com');
  });

  test('an email that is already confirmed cannot register again', async () => {
    db.setRules(rules({ existing: [{ user_id: 3, email_verified: 1 }] }));
    await expect(register({ name: 'Mei', email: 'mei@example.com', password: 'Password123' })).rejects.toMatchObject({ status: 409 });
    expect(sendMail).not.toHaveBeenCalled();
  });

  test('an unconfirmed email can register again and gets a new code', async () => {
    db.setRules(rules({ existing: [{ user_id: 9, email_verified: 0 }] }));
    await register({ name: 'Mei Ling', email: 'mei@example.com', password: 'Password123' });
    expect(db.ran('UPDATE users SET name')).toBe(true);
    expect(db.ran('INSERT INTO users')).toBe(false);
    expect(sendMail).toHaveBeenCalledTimes(1);
  });

  test('the right code confirms the email and logs the person in', async () => {
    const { code } = await registerMei();
    db.calls.length = 0;
    const res = await verifyEmail({ email: 'mei@example.com', code });
    expect(db.ran('UPDATE users SET email_verified = 1')).toBe(true);
    expect(res.token).toEqual(expect.any(String));
    expect(res.user.email).toBe('mei@example.com');
  });

  test('a wrong code is refused and counted', async () => {
    await registerMei();
    db.calls.length = 0;
    await expect(verifyEmail({ email: 'mei@example.com', code: '000000' })).rejects.toMatchObject({ status: 400 });
    expect(db.ran('attempts = attempts + 1')).toBe(true);
    expect(db.ran('UPDATE users SET email_verified = 1')).toBe(false);
  });

  test('after 5 wrong tries even the right code is refused', async () => {
    const { code } = await registerMei();
    db.setRules(rules({ attempts: 5 }));
    await expect(verifyEmail({ email: 'mei@example.com', code })).rejects.toMatchObject({ status: 429 });
  });

  test('logging in before confirming is refused and sends a new code', async () => {
    db.setRules([[/SELECT \* FROM users WHERE email = \?/, [{ user_id: 9, name: 'Mei', email: 'mei@example.com', password_hash: await bcrypt.hash('Password123', 4), is_active: 1, email_verified: 0 }]],
      [/INSERT INTO email_verifications/, { insertId: 1 }]]);
    await expect(login({ email: 'mei@example.com', password: 'Password123' })).rejects.toMatchObject({ status: 403, message: NOT_VERIFIED });
    expect(sendMail).toHaveBeenCalledTimes(1);
  });
});

describe('notification preferences', () => {
  const notificationRows = () => db.paramsOf('INSERT INTO notifications')[0];

  test('people who switched a kind off are skipped, everyone else still gets it', async () => {
    db.setRules([[/FROM user_notification_prefs WHERE user_id IN/, [{ user_id: 2 }]]]);

    await notifyMany([1, 2, 3], { type: 'new_post', title: 'New post', body: 'Hello' });

    expect(notificationRows().map((r) => r[0])).toEqual([1, 3]);
  });

  test('important notifications ignore the preferences', async () => {
    db.setRules([
      [/FROM user_notification_prefs/, [{ user_id: 2 }]],
      [/COUNT\(\*\) AS n FROM motivation_messages/, [{ n: 1 }]],
      [/SELECT message FROM motivation_messages/, [{ message: 'Keep going!' }]],
    ]);

    await notifyMany([1, 2], { type: 'review_result', title: 'Photo not accepted', body: 'Blurry' });

    expect(db.ran('FROM user_notification_prefs')).toBe(false);
    expect(notificationRows().map((r) => r[0])).toEqual([1, 2]);
  });

  test('an announcement respects the announcements switch', async () => {
    db.setRules([[/FROM user_notification_prefs WHERE user_id IN/, [{ user_id: 1 }]]]);
    await notifyMany([1, 2], { type: 'system', pref: 'announcements', title: 'Hi', body: 'News' });
    expect(db.paramsOf('user_notification_prefs')).toEqual([[1, 2]]);
    expect(notificationRows().map((r) => r[0])).toEqual([2]);
  });

  test('nobody is notified when everyone opted out', async () => {
    db.setRules([[/FROM user_notification_prefs WHERE user_id IN/, [{ user_id: 1 }, { user_id: 2 }]]]);
    await notifyMany([1, 2], { type: 'new_follower', title: 'x', body: 'y' });
    expect(db.ran('INSERT INTO notifications')).toBe(false);
  });

  test('everything is on by default, and an update changes only what was sent', async () => {
    db.setRules([[/SELECT reminders, community, announcements/, []]]);
    expect(await getPreferences(4)).toEqual({ reminders: true, community: true, announcements: true });

    const next = await updatePreferences(4, { community: false });
    expect(next).toEqual({ reminders: true, community: false, announcements: true });
    expect(db.paramsOf('INSERT INTO user_notification_prefs')).toEqual([4, 1, 0, 1]);
  });
});
