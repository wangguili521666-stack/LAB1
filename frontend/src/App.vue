<script setup>
import { watch, computed, onMounted, onUnmounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { isAuthenticated, getToken } from './utils/request.js'
import AppIcon from './components/AppIcon.vue'
import { canVisit, homeFor, canBookSeat } from './utils/pageAccess.js'
import { navigationUser, refreshNavigationUser } from './utils/navigationIdentity.js'
const route = useRoute(),
  router = useRouter()
const links = [
  {to:'/resource-admin',name:'教室与座位',icon:'room',note:'资源维护'},
  {to:'/college-admin',name:'学院管理',icon:'room',note:'学生与教室'},
  {to:'/role-admin',name:'角色权限',icon:'user',note:'管理员配置'},
  {to:'/checkin-screen',name:'教室签到屏幕',icon:'room',note:'每日现场签到码'},
  { to: '/messages', name: '我的消息', icon: 'user', note: '查看预约提醒与通知' },
  { to: '/m1', name: '座位预约', icon: 'seat', note: '找一个专注的角落' },
  { to: '/m2', name: '教室申请', icon: 'room', note: '让交流有处发生' },
  { to: '/m3', name: '物业报修', icon: 'repair', note: '一起照顾我们的校园' },
  { to: '/profile', name: '个人中心', icon: 'user', note: '管理你的校园账号' },
]
const visibleLinks = computed(() => links.filter(link => canVisit(navigationUser.value, link.to)).map(link => {
  if (link.to === '/m1' && !canBookSeat(navigationUser.value)) return {...link,name:'预约管理',note:'预约管理工作台'}
  if (link.to === '/m2' && !navigationUser.value?.permissions?.includes('classroom:apply') && !navigationUser.value?.roles?.includes('SYSTEM_ADMIN')) return {...link,name:'教室审批',note:'处理待审申请'}
  return link
}))
async function recheck() {
  if (!getToken() || !route.meta.requiresAuth) return
  const user = await refreshNavigationUser()
  if (getToken() && route.path !== '/profile' && !canVisit(user,route.path)) router.replace(homeFor(user))
}
onMounted(() => window.addEventListener('focus',recheck))
onUnmounted(() => window.removeEventListener('focus',recheck))
watch(getToken,(token,previous) => { if (token && previous) recheck() })
watch(isAuthenticated, (value) => {
  if (!value && route.meta.requiresAuth)
    router.replace({ path: '/login', query: { redirect: route.fullPath } })
})
</script>
<template>
  <a class="skip-link" href="#main">跳转到主要内容</a>
  <div v-if="route.path !== '/login' && !route.meta.kiosk && isAuthenticated()" class="app-shell">
    <aside class="sidebar">
      <router-link :to="homeFor(navigationUser)" class="brand"
        ><span class="brand-mark"><AppIcon name="campus" /></span
        ><span
          >校园资源<span class="brand-caption">CAMPUS SERVICES</span></span
        ></router-link
      >
      <p class="nav-label">校园服务</p>
      <nav aria-label="主导航">
        <router-link
          v-for="link in visibleLinks"
          :key="link.to"
          :to="link.to"
          class="nav-item"
          ><AppIcon :name="link.icon" /><span
            >{{ link.name }}<small>{{ link.note }}</small></span
          ></router-link
        >
      </nav>
      <div class="sidebar-note">
        <span class="live-dot"></span> 更好的校园生活
        <p>让每一份资源，恰好为你所用。</p>
      </div>
    </aside>
    <div class="workspace">
      <header class="topbar">
        <span
          >服务大厅 <span class="crumb">/</span>
          <strong>{{ visibleLinks.find(link => link.to === route.path)?.name || route.meta.title }}</strong></span
        ><span class="topbar-note">学习 · 连接 · 生活</span>
      </header>
      <main id="main" class="main-content"><router-view /></main>
      <footer>校园资源服务平台 <span>为专注与成长，留一片空间。</span></footer>
    </div>
  </div>
  <main v-else id="main"><router-view /></main>
</template>
