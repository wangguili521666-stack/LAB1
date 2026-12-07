<script setup>
import { ref, onMounted } from 'vue'
import { request } from '../utils/request.js'
const props = defineProps({
  inputId: {type:String, required:true},
  registration: Boolean,
})
const value = defineModel({type:String, default:''})
const colleges = ref([]), loading = ref(false), failed = ref(false)
async function load() {
  loading.value = true
  failed.value = false
  try {
    colleges.value = props.registration
      ? await request('/api/d1/auth/colleges',{auth:false})
      : await request('/api/d1/colleges')
  } catch {
    failed.value = true
  } finally {
    loading.value = false
  }
}
onMounted(load)
</script>

<template>
  <div class="college-select">
    <label :for="inputId">学院 <small>选填</small></label>
    <select :id="inputId" v-model="value" :disabled="loading">
      <option value="">{{ loading ? '正在加载学院…' : registration ? '暂不选择' : '不限学院' }}</option>
      <option v-for="college in colleges" :key="college.id" :value="String(college.id)">{{ college.name }}</option>
    </select>
    <span v-if="failed" role="status">学院列表加载失败。<button type="button" @click="load">重试</button></span>
  </div>
</template>
<style scoped>
.college-select{display:grid;gap:5px;min-width:0;align-content:start}
select{width:100%;min-width:0;padding:8px;font:inherit;border:1px solid #bbc9c4;border-radius:7px;background:white;color:#253b36}
</style>
