import { randomUUID } from 'node:crypto'
import { pool } from './db.js'
import { admin } from './rbac.js'

export async function mutate(req, action, target, work, targetType = 'RBAC') {
  const connection = await pool.getConnection()
  try {
    await connection.beginTransaction()
    await connection.query('SELECT id FROM rbac_lock WHERE id=1 FOR UPDATE')
    await admin(req.user.id, connection)
    const data = await work(connection)
    const event = {
      module: 'D1', source_event_id: randomUUID(), user_id: String(req.user.id),
      action, target_type: targetType, target_id: target || (targetType === 'COLLEGE' ? data.id : null),
      result: 'SUCCESS', occurred_at: new Date().toISOString()
    }
    await connection.query('INSERT INTO rbac_audit_outbox(payload) VALUES (?)', [JSON.stringify(event)])
    await connection.commit()
    return data
  } catch (error) {
    await connection.rollback()
    throw error
  } finally {
    connection.release()
  }
}
