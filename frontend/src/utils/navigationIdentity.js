import { computed, shallowRef } from 'vue'
import { getToken, request } from './request.js'

const session = shallowRef(null)
export const navigationUser = computed(() => session.value?.token === getToken() ? session.value?.user : null)
let revision = 0
export async function refreshNavigationUser() {
  const token = getToken(), version = ++revision
  let user = null
  if (token) {
    try { user = await request('/api/d1/users/me') } catch { /* Profile offers a retry if identity is unavailable. */ }
  }
  if (version === revision && token === getToken()) session.value = {token, user}
  return navigationUser.value
}
