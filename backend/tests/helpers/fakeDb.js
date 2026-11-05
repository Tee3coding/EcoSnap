import { jest } from '@jest/globals';

// A scripted stand-in for the MySQL pool. Give it rules: [regex, (params, sql) => result].
// The first rule whose regex matches the SQL text answers the query. A result is the first
// element of mysql2's [rows, fields] pair: an array of rows for SELECTs, or an object such as
// { affectedRows: 1, insertId: 5 } for writes. Unmatched SELECTs return no rows and unmatched
// writes return { affectedRows: 1, insertId: 1 }.
export function createFakeDb(rules = []) {
  const calls = []; // every query that ran, in order: { sql, params }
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
    // true if a query containing this text ran
    ran: (text) => calls.some((c) => c.sql.includes(text)),
    // the params of the first query containing this text
    paramsOf: (text) => calls.find((c) => c.sql.includes(text))?.params,
  };
}
