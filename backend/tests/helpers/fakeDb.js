import { jest } from '@jest/globals';

export function createFakeDb(rules = []) {
  const calls = [];
  let rulesInUse = rules;

  const run = async (sql, params = []) => {
    calls.push({ sql: sql.replace(/\s+/g, ' ').trim(), params });
    for (const [pattern, answer] of rulesInUse) {
      if (pattern.test(sql)) {
        const result = typeof answer === 'function' ? answer(params, sql) : answer;
        return [result, []];
      }
    }
    return [/^\s*select/i.test(sql) ? [] : { affectedRows: 1, insertId: 1 }, []];
  };

  const conn = {
    query: jest.fn(run),
    beginTransaction: jest.fn(async () => {}),
    commit: jest.fn(async () => {}),
    rollback: jest.fn(async () => {}),
    release: jest.fn(),
  };
  const pool = { query: jest.fn(run), getConnection: jest.fn(async () => conn) };

  return {
    pool,
    conn,
    calls,
    setRules: (r) => { rulesInUse = r; },
    ran: (text) => calls.some((c) => c.sql.includes(text)),
    paramsOf: (text) => calls.find((c) => c.sql.includes(text))?.params,
  };
}
