import { pool } from './db.js'

export async function listActiveColleges() {
  const [rows] = await pool.query(
    'SELECT id,name FROM colleges WHERE id NOT IN (SELECT college_id FROM archived_colleges) ORDER BY name,id'
  )
  return rows
}
