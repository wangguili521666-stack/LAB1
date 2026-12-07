import test from 'node:test'
import assert from 'node:assert/strict'
import { canVisit, homeFor } from '../src/utils/pageAccess.js'

test('维修工只显示工单、消息和个人中心，兼任角色叠加', () => {
  const worker={roles:['REPAIR_WORKER'],permissions:['repair:work']}
  for(const path of ['/m1','/m2','/college-admin','/role-admin','/resource-admin','/checkin-screen']) assert.ok(!canVisit(worker,path))
  for(const path of ['/m3','/messages','/profile']) assert.ok(canVisit(worker,path))
  assert.equal(homeFor(worker),'/m3')
  assert.ok(canVisit({...worker,roles:[...worker.roles,'STUDENT']},'/m1'))
})
test('自定义权限按实际授权和学院判断', () => {
  const user={roles:['CUSTOM'],permissions:['resource:manage','checkin:display','booking:read','classroom:approve_l1']}
  for(const path of ['/m1','/checkin-screen','/resource-admin']){
    assert.ok(!canVisit(user,path))
    assert.ok(canVisit({...user,college_id:'2'},path))
  }
  assert.ok(canVisit(user,'/m2'))
  assert.ok(!canVisit(user,'/role-admin'))
  assert.ok(canVisit({...user,permissions:['booking:configure']},'/m1'))
})
