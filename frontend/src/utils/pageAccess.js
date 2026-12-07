export function canBookSeat(user) {
  return user?.roles?.some(role => ['STUDENT','TEACHER','SYSTEM_ADMIN'].includes(role)) ?? false
}
export function canVisit(user, path) {
  if (!user || (user.status && user.status !== 'ACTIVE')) return false
  const system = user.roles?.includes('SYSTEM_ADMIN')
  const has = permission => user.permissions?.includes(permission)
  switch (path) {
    case '/profile':
    case '/messages':
    case '/m3': return true
    case '/role-admin':
    case '/college-admin': return system
    case '/resource-admin': return system || Boolean(user.college_id && has('resource:manage'))
    case '/checkin-screen': return system || Boolean(user.college_id && has('checkin:display'))
    case '/m1': return canBookSeat(user) || Boolean(has('booking:read_all') || has('booking:configure') || (user.college_id && has('booking:read')))
    case '/m2': return system || ['classroom:apply','classroom:approve_l1','classroom:approve_l2'].some(has)
    default: return false
  }
}
export function homeFor(user) {
  return ['/m1','/m2','/m3'].find(path => canVisit(user, path)) || '/profile'
}
