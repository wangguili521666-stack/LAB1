import 'dotenv/config';
import mysql from 'mysql2/promise';
import bcrypt from 'bcryptjs';
import { readdir, readFile } from 'node:fs/promises';
const files = (await readdir(new URL('./seeds/', import.meta.url))).filter(f => f.endsWith('.sql')).sort();
if (files.length) {
  for (const key of ['DB_HOST','DB_NAME','DB_USER','DB_PASSWORD']) if (!process.env[key]) throw Error(`缺少 ${key}`);
  const c = await mysql.createConnection({host:process.env.DB_HOST, port:Number(process.env.DB_PORT || 3306), database:process.env.DB_NAME, user:process.env.DB_USER, password:process.env.DB_PASSWORD, multipleStatements:true});
  try {
    const [[lock]] = await c.query('SELECT GET_LOCK(?,30) AS acquired', ['lab1_seed_' + process.env.DB_NAME]);
    if (Number(lock.acquired) !== 1) throw Error('无法获得种子锁');
    const demoPassword = process.env.D1_DEMO_ADMIN_PASSWORD;
    if (demoPassword && Buffer.byteLength(demoPassword, 'utf8') > 72) {
      throw Error('D1_DEMO_ADMIN_PASSWORD 不能超过 72 个 UTF-8 字节');
    }
    const demoEnabled = process.env.D1_ENABLE_DEMO_LOGINS === 'true';
    const demoHash = demoPassword && !demoEnabled ? await bcrypt.hash(demoPassword, 12) : null;
    let previousAdminHash = null;
    if (demoEnabled && demoPassword) {
      const [[admin]] = await c.execute('SELECT password_hash FROM users WHERE username = ?', ['demo_system']);
      if (admin && await bcrypt.compare(demoPassword, admin.password_hash)) previousAdminHash = admin.password_hash;
    }
    await c.execute('SET @demo_logins_enabled = ?, @previous_admin_hash = ?', [demoEnabled ? 1 : 0, previousAdminHash]);
    await c.execute('SET @demo_admin_login_hash = ?', [demoHash]);
    await c.beginTransaction();
    for (const file of files) await c.query(await readFile(new URL('./seeds/' + file, import.meta.url), 'utf8'));
    await c.commit();
    console.log('种子数据已同步');
  } catch (error) { await c.rollback(); throw error; }
  finally { await c.end(); }
}
