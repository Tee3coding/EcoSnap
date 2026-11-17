import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';

// Shown for a category that has no tip of its own yet, so no category ever looks empty
const DEFAULT_TIPS = {
  plastic: ['Rinse bottles and remove the caps', 'Flatten bottles to save space', 'Check the number inside the recycling triangle'],
  paper: ['Keep paper dry and clean', 'Remove plastic windows and staples if you can', 'Flatten cardboard boxes'],
  glass: ['Rinse bottles and jars', 'Remove lids and caps', 'Do not put broken glass, mirrors or light bulbs in'],
  metal: ['Rinse food cans', 'Crush drink cans to save space', 'Keep aluminium foil clean and scrunch it into a ball'],
  organic: ['Keep food scraps free of plastic', 'Drain liquids before binning', 'Use peels and coffee grounds for compost if you can'],
  ewaste: ['Take old phones, chargers and batteries to a collection point', 'Never put batteries in the normal bin', 'Wipe your personal data before handing in a device'],
};

// ---------- Recycling guide for residents: what each category is worth, plus tips ----------
export async function getGuide() {
  const [cats] = await pool.query(
    `SELECT category_id, category_name, points_per_unit, description FROM waste_categories
     WHERE is_active = 1 AND category_name <> 'unclear' ORDER BY category_id`);
  const [tips] = await pool.query(
    `SELECT t.tip_id, t.category_id, t.tip_text FROM tips t WHERE t.is_active = 1 ORDER BY t.tip_id`);

  return {
    categories: cats.map((c) => ({
      id: c.category_id,
      name: c.category_name,
      pointsPerUnit: c.points_per_unit,
      description: c.description,
      tips: (() => {
        const own = tips.filter((t) => t.category_id === c.category_id).map((t) => t.tip_text);
        return own.length ? own : DEFAULT_TIPS[c.category_name] ?? [];
      })(),
    })),
    generalTips: tips.filter((t) => t.category_id === null).map((t) => t.tip_text),
  };
}

// ---------- Admin: manage the tips ----------
const toDto = (r) => ({
  id: r.tip_id, categoryId: r.category_id, category: r.category_name ?? null,
  text: r.tip_text, isActive: Boolean(r.is_active),
});

const SELECT = `SELECT t.tip_id, t.category_id, c.category_name, t.tip_text, t.is_active
                FROM tips t LEFT JOIN waste_categories c ON c.category_id = t.category_id`;

export async function listTips() {
  const [rows] = await pool.query(`${SELECT} ORDER BY t.tip_id`);
  return rows.map(toDto);
}

// A category name (plastic, paper...) to its id; null means a general tip; undefined means unchanged
async function categoryIdFor(name) {
  if (name === null || name === undefined) return name;
  const [rows] = await pool.query('SELECT category_id FROM waste_categories WHERE category_name = ?', [name]);
  if (!rows.length) throw new AppError('Unknown category', 400);
  return rows[0].category_id;
}

export async function createTip({ text, category = null }) {
  const categoryId = (await categoryIdFor(category)) ?? null;
  const [r] = await pool.query('INSERT INTO tips (category_id, tip_text) VALUES (?, ?)', [categoryId, text]);
  const [rows] = await pool.query(`${SELECT} WHERE t.tip_id = ?`, [r.insertId]);
  return toDto(rows[0]);
}

export async function updateTip(id, { text, category, isActive }) {
  const categoryId = await categoryIdFor(category);
  const fields = [];
  const params = [];
  if (text !== undefined) { fields.push('tip_text = ?'); params.push(text); }
  if (categoryId !== undefined) { fields.push('category_id = ?'); params.push(categoryId); }
  if (isActive !== undefined) { fields.push('is_active = ?'); params.push(isActive ? 1 : 0); }
  if (!fields.length) throw new AppError('Nothing to update', 400);
  const [r] = await pool.query(`UPDATE tips SET ${fields.join(', ')} WHERE tip_id = ?`, [...params, id]);
  if (r.affectedRows === 0) throw new AppError('Tip not found', 404);
  const [rows] = await pool.query(`${SELECT} WHERE t.tip_id = ?`, [id]);
  return toDto(rows[0]);
}

export async function deleteTip(id) {
  const [r] = await pool.query('DELETE FROM tips WHERE tip_id = ?', [id]);
  if (r.affectedRows === 0) throw new AppError('Tip not found', 404);
  return { id };
}
