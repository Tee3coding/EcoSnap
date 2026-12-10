import { toCsv } from '../../src/services/export.service.js';
import { permissionsFor, ADMIN_ROLES, ALL_PERMISSIONS } from '../../src/utils/permissions.js';

describe('toCsv', () => {
  test('writes a header row and quotes cells that need it', () => {
    const csv = toCsv(['id', 'name', 'note'], [
      { id: 1, name: 'Ben, Tan', note: 'said "hi"' },
      { id: 2, name: 'Eva', note: 'line1\nline2' },
    ]);
    expect(csv).toBe('id,name,note\r\n1,"Ben, Tan","said ""hi"""\r\n2,Eva,"line1\nline2"\r\n');
  });

  test('leaves empty values blank and formats dates', () => {
    const csv = toCsv(['a', 'b', 'c'], [{ a: null, b: undefined, c: new Date('2026-11-06T10:20:30Z') }]);
    expect(csv).toBe('a,b,c\r\n,,2026-11-06 10:20:30\r\n');
  });

  test('stops spreadsheet formulas from running', () => {
    const csv = toCsv(['t'], [{ t: '=HYPERLINK("http://evil")' }, { t: '+1' }, { t: '-1' }, { t: '@x' }]);
    const lines = csv.trim().split('\r\n').slice(1);
    for (const l of lines) expect(l.replace(/^"/, '')).toMatch(/^'/);
  });
});

describe('permissionsFor', () => {
  test('super administrators can do everything', () => {
    expect(permissionsFor('super')).toEqual(ALL_PERMISSIONS);
  });

  test('an administrator with no level (older data) is treated as super', () => {
    expect(permissionsFor(null)).toEqual(ALL_PERMISSIONS);
    expect(permissionsFor(undefined)).toEqual(ALL_PERMISSIONS);
  });

  test('reviewers and moderators only get their own areas', () => {
    expect(permissionsFor('reviewer')).toEqual(expect.arrayContaining(['review', 'rewards']));
    expect(permissionsFor('reviewer')).not.toContain('admins');
    expect(permissionsFor('moderator')).toEqual(expect.arrayContaining(['community', 'users']));
    expect(permissionsFor('moderator')).not.toContain('review');
  });

  test('only super may manage administrators or read the audit log', () => {
    for (const role of ADMIN_ROLES.filter((r) => r !== 'super')) {
      expect(permissionsFor(role)).not.toContain('admins');
      expect(permissionsFor(role)).not.toContain('audit');
    }
  });

  test('an unknown level gets nothing', () => {
    expect(permissionsFor('hacker')).toEqual([]);
  });
});

describe('email sender name', () => {
  test('the name is taken from MAIL_FROM, with EcoSnap as the fallback', async () => {
    const { senderName } = await import('../../src/utils/mailer.js');
    expect(senderName('EcoSnap <eco@example.com>')).toBe('EcoSnap');
    expect(senderName('"EcoSnap Team" <eco@example.com>')).toBe('EcoSnap Team');
    expect(senderName('eco@example.com')).toBe('EcoSnap');
  });
});
