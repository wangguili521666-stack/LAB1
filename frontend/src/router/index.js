import { createRouter, createWebHistory } from 'vue-router'
import { getToken } from '../utils/request.js'

import { canVisit, homeFor, canBookSeat } from '../utils/pageAccess.js'
import { refreshNavigationUser, navigationUser } from '../utils/navigationIdentity.js'

const router = createRouter({
  history: createWebHistory(),
  routes: [
    {
      path: '/login',
      component: () => import('../views/Login.vue'),
      meta: { title: '登录' },
    },
    {
      path: '/m1',
      component: () => import('../views/M1.vue'),
      props: () => ({ personalAccess: canBookSeat(navigationUser.value) }),
      meta: { title: '座位预约', requiresAuth: true },
    },
    {
      path: '/m2',
      component: () => import('../views/M2.vue'),
      meta: { title: '教室申请', requiresAuth: true },
    },
    {
      path: '/m3',
      component: () => import('../views/M3.vue'),
      meta: { title: '物业报修', requiresAuth: true },
    },
    {
      path: '/profile',
      component: () => import('../views/Profile.vue'),
      meta: { title: '个人中心', requiresAuth: true },
    },
    {path:'/resource-admin',component:()=>import('../views/ResourceAdmin.vue'),meta:{title:'教室与座位管理',requiresAuth:true}},
    {path:'/college-admin',component:()=>import('../views/CollegeAdmin.vue'),meta:{title:'学院管理',requiresAuth:true}},
    {path:'/role-admin',component:()=>import('../views/RoleAdmin.vue'),meta:{title:'角色权限管理',requiresAuth:true}},
    {path:'/checkin-screen',component:()=>import('../views/CheckinScreen.vue'),meta:{title:'教室签到屏幕',requiresAuth:true,kiosk:true}},
    { path: '/messages', component: () => import('../views/Messages.vue'), meta: {title: '我的消息', requiresAuth: true} },
    { path: '/:pathMatch(.*)*', redirect: '/m1' },
  ],
  scrollBehavior: () => ({ top: 0 }),
})
router.beforeEach(async to => {
  const login = {path:'/login',query:{redirect:to.fullPath}}
  if (!getToken()) return to.meta.requiresAuth ? login : true
  const user = await refreshNavigationUser()
  if (!getToken()) return to.path === '/login' ? true : login
  if (to.path === '/login') return homeFor(user)
  if (to.path !== '/profile' && !canVisit(user, to.path)) return homeFor(user)
})
router.afterEach((to) => {
  document.title = `${to.meta.title || '首页'} · 校园资源服务平台`
})
export default router
