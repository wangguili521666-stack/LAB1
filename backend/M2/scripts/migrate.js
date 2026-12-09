import fs from 'node:fs'
import path from 'node:path'
import { setTimeout as delay } from 'node:timers/promises'
import { fileURLToPath, pathToFileURL } from 'node:url'
import mysql from 'mysql2/promise'
import { config } from '../src/config.js'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const MIGRATIONS_DIR = path.join(__dirname, '..', 'migrations')

const transientConnectionErrors = new Set([
  'ECONNREFUSED', 'ETIMEDOUT', 'ECONNRESET', 'EAI_AGAIN', 'ENOTFOUND',
  'EHOSTUNREACH', 'ENETUNREACH', 'PROTOCOL_CONNECTION_LOST', 'ER_SERVER_SHUTDOWN',
])

async function connectWhenReady() {
  const options = {
    host: config.db.host,
    port: config.db.port,
    database: config.db.database,
    user: config.db.user,
    password: config.db.password,
    charset: 'utf8mb4',
    multipleStatements: true,
  }

  for (let attempt = 1; ; attempt++) {
    try {
      return await mysql.createConnection(options)
    } catch (err) {
      if (!transientConnectionErrors.has(err.code) || attempt >= 30) throw err
      console.warn(`等待 MySQL 就绪（${err.code}），2 秒后重试（${attempt}/30）。`)
      await delay(2000)
    }
  }
}

export async function runMigrations() {
  const conn = await connectWhenReady()
  try {
    const [[lock]] = await conn.query("SELECT GET_LOCK(?, 30) AS acquired", [config.db.database + "_migration"]);
    if (Number(lock.acquired) !== 1) throw Error("无法获得迁移锁");
    await conn.query(
      `CREATE TABLE IF NOT EXISTS schema_migrations (
        filename VARCHAR(255) NOT NULL PRIMARY KEY,
        applied_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci`,
    )

    const [appliedRows] = await conn.query('SELECT filename FROM schema_migrations')
    const applied = new Set(appliedRows.map((row) => row.filename))
    const files = fs.readdirSync(MIGRATIONS_DIR).filter((file) => file.endsWith('.sql')).sort()

    for (const file of files) {
      if (applied.has(file)) {
        console.log(`skip  ${file}`)
        continue
      }
      const sql = fs.readFileSync(path.join(MIGRATIONS_DIR, file), 'utf8')
      await conn.query(sql)
      await conn.query('INSERT INTO schema_migrations (filename) VALUES (?)', [file])
      console.log(`apply ${file}`)
    }
    console.log('迁移完成。')
  } finally {
    await conn.end()
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  runMigrations().catch((err) => {
    console.error('迁移失败：', err)
    process.exit(1)
  })
}
