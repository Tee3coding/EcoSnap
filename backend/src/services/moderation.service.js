import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { adminSetPostHidden, adminSetCommentHidden, adminDeleteComment } from './community.service.js';
import { warnUser } from './adminUsers.service.js';

const clamp = (n, min, max) => Math.min(max, Math.max(min, n));
const snippet = (t, n = 140) => {
  const s = String(t ?? '').replace(/\s+/g, ' ').trim();
  return s.length > n ? `${s.slice(0, n - 3)}...` : s;
};

// Reports from residents, with a preview of what was reported
export async function listReports({ status = 'open', page = 1, limit = 20 } = {}) {
  if (!['open', 'resolved', 'dismissed', 'all'].includes(status)) throw new AppError('Invalid status', 400);
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = clamp(Number.parseInt(limit, 10) || 20, 1, 50);
  const where = status === 'all' ? '' : 'WHERE r.status = ?';
  const params = status === 'all' ? [] : [status];

  const [rows] = await pool.query(
    `SELECT r.report_id, r.target_type, r.target_id, r.reason, r.status, r.note, r.created_at, r.handled_at,
            rp.name AS reporter_name,
            COALESCE(po.content, co.content) AS content,
            COALESCE(po.status, co.status) AS content_status,
            COALESCE(pu.user_id, cu.user_id, tu.user_id) AS owner_id,
            COALESCE(pu.name, cu.name, tu.name) AS owner_name,
            (SELECT COUNT(*) FROM reports r2
             WHERE r2.target_type = r.target_type AND r2.target_id = r.target_id) AS report_count
     FROM reports r
     JOIN users rp ON rp.user_id = r.reporter_id
     LEFT JOIN posts po ON r.target_type = 'post' AND po.post_id = r.target_id
     LEFT JOIN users pu ON pu.user_id = po.user_id
     LEFT JOIN comments co ON r.target_type = 'comment' AND co.comment_id = r.target_id
     LEFT JOIN users cu ON cu.user_id = co.user_id
     LEFT JOIN users tu ON r.target_type = 'user' AND tu.user_id = r.target_id
     ${where} ORDER BY r.report_id DESC LIMIT ? OFFSET ?`,
    [...params, l, (p - 1) * l]
  );
  const [[{ n }]] = await pool.query(`SELECT COUNT(*) AS n FROM reports r ${where}`, params);

  return {
    items: rows.map((r) => ({
      id: r.report_id,
      targetType: r.target_type,
      targetId: r.target_id,
      reason: r.reason,
      status: r.status,
      note: r.note,
      createdAt: r.created_at,
      handledAt: r.handled_at,
      reporterName: r.reporter_name,
      preview: r.target_type === 'user' ? null : (r.content === null ? null : snippet(r.content)),
      contentStatus: r.content_status ?? null, // 'hidden' once moderated; null if the content was deleted
      owner: r.owner_id ? { id: r.owner_id, name: r.owner_name } : null,
      reportCount: Number(r.report_count),
    })),
    page: p, limit: l, total: Number(n),
  };
}

// dismiss: nothing wrong. hide: hide the post or comment. delete: remove the comment.
// warn: send the author a warning. Every other open report on the same target is closed too.
export async function resolveReport(adminId, reportId, { action, note }) {
  const [rows] = await pool.query('SELECT * FROM reports WHERE report_id = ?', [reportId]);
  if (!rows.length) throw new AppError('Report not found', 404);
  const report = rows[0];
  if (report.status !== 'open') throw new AppError('This report was already handled', 409);

  if (action !== 'dismiss' && !note) throw new AppError('Please give a reason', 400);
  const type = report.target_type;
  const id = report.target_id;

  if (action === 'hide' && type === 'user') throw new AppError('Choose warn or dismiss for a user report', 400);
  if (action === 'delete' && type !== 'comment') throw new AppError('Only comments can be deleted', 400);

  if (action === 'hide') {
    try {
      if (type === 'post') await adminSetPostHidden(adminId, id, true, note);
      else await adminSetCommentHidden(adminId, id, true, note);
    } catch (err) {
      if (err.status !== 409) throw err; // already hidden is fine
    }
  } else if (action === 'delete') {
    await adminDeleteComment(adminId, id, note);
  } else if (action === 'warn') {
    let ownerId = id;
    if (type === 'post') ownerId = (await pool.query('SELECT user_id FROM posts WHERE post_id = ?', [id]))[0][0]?.user_id;
    if (type === 'comment') ownerId = (await pool.query('SELECT user_id FROM comments WHERE comment_id = ?', [id]))[0][0]?.user_id;
    if (!ownerId) throw new AppError('The author no longer exists', 404);
    await warnUser(adminId, ownerId, note);
  }

  const status = action === 'dismiss' ? 'dismissed' : 'resolved';
  await pool.query(
    `UPDATE reports SET status = ?, handled_by = ?, handled_at = NOW(), note = ?
     WHERE target_type = ? AND target_id = ? AND status = 'open'`,
    [status, adminId, note ?? null, type, id]
  );
  await pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, 'resolve_report', 'report', ?, ?)`,
    [adminId, reportId, JSON.stringify({ action, target: `${type}:${id}`, note: note ?? null })]
  );
  return { id: reportId, status };
}
