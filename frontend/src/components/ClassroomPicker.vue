<script setup>
import { onMounted, ref } from 'vue'
import { request } from '../utils/request.js'

const props = defineProps({
  inputId: { type: String, required: true },
  required: Boolean,
  wholeOnly: Boolean,
})
const value = defineModel({ type: String, default: '' })
const rooms = ref([]), loading = ref(false), failed = ref(false)

async function load() {
  loading.value = true
  failed.value = false
  try {
    const options = []
    for (let page = 1; ; page++) {
      const params = new URLSearchParams({page, page_size:100})
      if (props.wholeOnly) {
        params.set('is_bookable_whole', 'true')
        params.set('status', 'AVAILABLE')
      }
      const data = await request('/api/d2/classrooms?' + params)
      options.push(...data.items)
      if (data.items.length < 100 || options.length >= data.total) break
    }
    rooms.value = options
  } catch {
    failed.value = true
  } finally {
    loading.value = false
  }
}
onMounted(load)
</script>
<template>
  <div class="classroom-picker">
    <label :for="inputId">教室 ID{{ required ? '' : '（选填）' }}</label>
    <select aria-label="按教学楼和房间号选择教室" :value="rooms.some(r => r.id === value) ? value : ''" :disabled="loading" @change="value = $event.target.value">
      <option value="">{{ loading ? '正在加载教室…' : '选择教室' }}</option>
      <option v-for="r in rooms" :key="r.id" :value="r.id">ID {{ r.id }} · {{ r.building }} · {{ r.room_number }}</option>
    </select>
    <input :id="inputId" v-model.trim="value" inputmode="numeric" pattern="[1-9][0-9]*" :required="required" placeholder="或手动输入教室 ID">
    <span v-if="failed" role="status">教室列表加载失败。<button type="button" @click="load">重试</button></span>
  </div>
</template>
<style scoped>
.classroom-picker{display:grid;gap:5px;min-width:0;align-content:start}
.classroom-picker select,.classroom-picker input{box-sizing:border-box;width:100%;min-width:0;font:inherit;border:1px solid #bbc9c4;background:white;color:#253b36;border-radius:7px;padding:8px}
</style>
