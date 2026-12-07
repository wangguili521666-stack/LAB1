import { Router } from 'express'
import { pool } from '../db.js'
import { admin, identifier, problem } from '../rbac.js'
import { authRequired } from '../middleware/auth.js'
import { mutate } from '../admin-mutation.js'
import { ok } from '../utils/response.js'

const router = Router()
const catalog = 'FROM colleges c LEFT JOIN archived_colleges a ON a.college_id=c.id'
const wrap = fn => (req, res, next) => Promise.resolve(fn(req, res)).catch(error =>
  next(error.code === 'ER_DUP_ENTRY' ? problem(409, '学院名称已存在（含已删除学院）') : error))
router.use(authRequired)

function nameOf(body) {
  const name = typeof body?.name === 'string' ? body.name.trim() : ''
  if (!name || [...name].length > 100) throw problem(400, '学院名称须为 1 至 100 个字符')
  return name
}

async function writableCollege(connection, id) {
  const [[college]] = await connection.query(
    `SELECT c.id ${catalog} WHERE c.id=? AND a.college_id IS NULL FOR UPDATE`, [id])
  if (!college) throw problem(404, '学院不存在或已删除')
}

router.get('/', wrap(async (req, res) => {
  await admin(req.user.id)
  const [rows] = await pool.query(`SELECT c.id,c.name,a.archived_at ${catalog} ORDER BY c.name,c.id`)
  res.json(ok(rows))
}))

router.post('/', wrap(async (req, res) => {
  const data = await mutate(req, 'COLLEGE_CREATE', null, async connection => {
    const name = nameOf(req.body)
    await connection.query('INSERT INTO colleges(name) VALUES (?)', [name])
    const [[row]] = await connection.query('SELECT CAST(LAST_INSERT_ID() AS CHAR) AS id')
    return { id: row.id, name }
  }, 'COLLEGE')
  res.status(201).json(ok(data))
}))

router.patch('/:id', wrap(async (req, res) => {
  const id = identifier(req.params.id)
  const data = await mutate(req, 'COLLEGE_UPDATE', id, async connection => {
    await writableCollege(connection, id)
    const name = nameOf(req.body)
    await connection.query('UPDATE colleges SET name=? WHERE id=?', [name,id])
    return { id, name }
  }, 'COLLEGE')
  res.json(ok(data))
}))

router.delete('/:id', wrap(async (req, res) => {
  const id = identifier(req.params.id)
  res.json(ok(await mutate(req, 'COLLEGE_DELETE', id, async connection => {
    await writableCollege(connection, id)
    await connection.query('INSERT INTO archived_colleges(college_id) VALUES (?)', [id])
    return { id }
  }, 'COLLEGE')))
}))

router.get('/:id/students', wrap(async (req, res) => {
  await admin(req.user.id)
  const id = identifier(req.params.id)
  const page = Number(req.query.page ?? 1)
  if (!Number.isSafeInteger(page) || page < 1 || page > 100000000) throw problem(400, '页码无效')
  const [[college]] = await pool.query('SELECT id FROM colleges WHERE id=?', [id])
  if (!college) throw problem(404, '学院不存在')
  const from = `FROM users u JOIN user_roles ur ON ur.user_id=u.id JOIN roles r ON r.id=ur.role_id
                WHERE u.college_id=? AND r.role_code='STUDENT'`
  const [[count]] = await pool.query(`SELECT COUNT(*) AS total ${from}`, [id])
  const [items] = await pool.query(`SELECT u.id,u.username,u.nickname ${from} ORDER BY u.id LIMIT 20 OFFSET ?`, [id,(page-1)*20])
  res.json(ok({items,total:Number(count.total),page,page_size:20}))
}))
export default router
