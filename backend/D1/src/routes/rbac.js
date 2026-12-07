import {Router} from 'express'
import {mutate} from '../admin-mutation.js'
import {pool} from '../db.js'
import {ok} from '../utils/response.js'
import {authRequired} from '../middleware/auth.js'
import {active,admin,identifier,codes,problem,identity} from '../rbac.js'
const router=Router(),wrap=fn=>(req,res,next)=>Promise.resolve(fn(req,res)).catch(next)
router.use((req,res,next)=> /^(\/roles(?:\/|$)|\/permissions$|\/users\/[^/]+\/roles$|\/admin\/users(?:$|\/[^/]+\/roles$))/.test(req.path)?next():next('router'));
router.use(authRequired)
router.get('/roles',wrap(async(req,res)=>{await admin(req.user.id);const [rs]=await pool.query('SELECT * FROM roles ORDER BY id');const [links]=await pool.query('SELECT rp.id_role,p.permission_code FROM role_permissions rp JOIN permissions p ON p.id=rp.id_permissions');res.json(ok(rs.map(r=>({...r,assignable:r.role_code!=='TEACHER_ADMIN',permissions:links.filter(x=>x.id_role===r.id).map(x=>x.permission_code)}))))}));
router.get('/permissions',wrap(async(req,res)=>{await admin(req.user.id);res.json(ok((await pool.query('SELECT * FROM permissions ORDER BY permission_code'))[0]))}));
router.post('/roles',wrap(async(req,res)=>{const b=req.body||{};if(typeof b.role_code!=='string'||! /^[A-Z][A-Z0-9_]{1,49}$/.test(b.role_code)||typeof b.role_name!=='string'||!b.role_name.trim()||b.role_name.length>50||(b.description!=null&&(typeof b.description!=='string'||b.description.length>255)))throw problem(400,'角色字段无效');if (b.role_code === 'TEACHER_ADMIN' || ['教师管理员','自习室管理员','教室管理员'].includes(b.role_name.trim())) {
  throw problem(400,'该名称或编码已保留，请使用现有的教室管理员角色或选择其他名称')
}
const data=await mutate(req,'ROLE_CREATE',null,async c=>{const [[old]]=await c.query('SELECT id FROM roles WHERE role_code=?',[b.role_code]);if(old)throw problem(409,'角色编码已存在');await c.query('INSERT INTO roles(role_code,role_name,description) VALUES (?,?,?)',[b.role_code,b.role_name.trim(),b.description||null]);return (await c.query('SELECT * FROM roles WHERE role_code=?',[b.role_code]))[0][0]});res.status(201).json(ok(data))}));
router.put('/roles/:id/permissions',wrap(async(req,res)=>{const rid=identifier(req.params.id),ps=codes(req.body?.permission_codes);res.json(ok(await mutate(req,'ROLE_PERMISSIONS_REPLACE',rid,async c=>{const [[r]]=await c.query('SELECT * FROM roles WHERE id=?',[rid]);if(!r)throw problem(404,'角色不存在');if(r.role_code==='TEACHER_ADMIN')throw problem(409,'历史授权仅可撤销');if(r.role_code==='SYSTEM_ADMIN')throw problem(409,'系统管理员为受保护角色，请配置其他业务角色');const [found]=ps.length?await c.query('SELECT id,permission_code FROM permissions WHERE permission_code IN (?)',[ps]):[[]];if(found.length!==ps.length)throw problem(400,'权限编码不存在');await c.query('DELETE FROM role_permissions WHERE id_role=?',[rid]);for(const p of found)await c.query('INSERT INTO role_permissions VALUES (?,?)',[rid,p.id]);return {role_id:rid,permissions:ps}})))}));
router.get('/users/:id/roles',wrap(async(req,res)=>{await admin(req.user.id);const u=await identity(identifier(req.params.id));if(!u)throw problem(404,'用户不存在');res.json(ok({user_id:u.id,roles:u.roles}))}));
async function replace(req, res) {
  const uid = identifier(req.params.id)
  const roles = codes(req.body?.role_codes ?? req.body?.roles)
  const data = await mutate(req, 'USER_ROLES_REPLACE', uid, async connection => {
    const user = await identity(uid, connection)
    if (!user) throw problem(404, '用户不存在')
    const [found] = roles.length
      ? await connection.query('SELECT id,role_code FROM roles WHERE role_code IN (?)', [roles])
      : [[]]
    const canonical = new Set(found.map(row => row.role_code))
    if (!roles.every(code => canonical.has(code))) throw problem(400, '角色编码无效')
    if (canonical.has('TEACHER_ADMIN') && !user.roles.includes('TEACHER_ADMIN')) throw problem(409, '历史授权不可新增分配')
    if (user.roles.includes('SYSTEM_ADMIN') && !canonical.has('SYSTEM_ADMIN')) {
      const [[count]] = await connection.query("SELECT COUNT(*) n FROM user_roles ur JOIN roles r ON r.id=ur.role_id JOIN users u ON u.id=ur.user_id WHERE r.role_code='SYSTEM_ADMIN' AND u.status='ACTIVE'")
      if (Number(count.n) <= 1) throw problem(409, '不能撤销最后一名启用的系统管理员')
    }

    let collegeId = user.college_id
    if (Object.hasOwn(req.body, 'college_id') && req.body.college_id !== collegeId) {
      collegeId = req.body.college_id === null ? null : identifier(req.body.college_id)
      if (collegeId !== null) {
        const [[college]] = await connection.query(
          'SELECT id FROM colleges WHERE id=? AND id NOT IN (SELECT college_id FROM archived_colleges)', [collegeId])
        if (!college) throw problem(409, '所选学院不存在或已删除，请重新选择')
      }
      await connection.query('UPDATE users SET college_id=? WHERE id=?', [collegeId, uid])
    }
    await connection.query('DELETE FROM user_roles WHERE user_id=?', [uid])
    for (const role of found) await connection.query('INSERT INTO user_roles(user_id,role_id) VALUES (?,?)', [uid,role.id])
    return {user_id:uid, roles, college_id:collegeId}
  })
  res.json(ok(data))
}
router.put('/users/:id/roles',wrap(replace));router.put('/admin/users/:id/roles',wrap(replace));
router.get('/admin/users',wrap(async(req,res)=>{await admin(req.user.id);const page=Number(req.query.page||1),size=Number(req.query.page_size||20);if(!Number.isSafeInteger(page)||page<1||!Number.isSafeInteger(size)||size<1||size>100)throw problem(400,'分页无效');const q=String(req.query.q||'');if(q.length>100)throw problem(400,'查询过长');const where=q?'WHERE username LIKE ? OR nickname LIKE ?':'',args=q?['%'+q+'%','%'+q+'%']:[];const [[count]]=await pool.query('SELECT COUNT(*) total FROM users '+where,args);const [users]=await pool.query('SELECT id FROM users '+where+' ORDER BY id LIMIT ? OFFSET ?',[...args,size,(page-1)*size]);res.json(ok({items:await Promise.all(users.map(u=>identity(u.id))),total:Number(count.total),page,page_size:size}))}));
export default router
