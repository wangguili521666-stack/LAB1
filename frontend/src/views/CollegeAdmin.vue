<script setup>
import { computed, onMounted, ref } from 'vue'
import { request } from '../utils/request.js'
import { useTask } from '../composables/useTask.js'

const base = '/api/d1/admin/colleges'
const { pending, error, success, run } = useTask()
const colleges = ref([]), ready = ref(false), archived = ref(false)
const editing = ref(null), name = ref(''), selected = ref(null)
const tab = ref('students'), result = ref(null)
const visible = computed(() => colleges.value.filter(c => Boolean(c.archived_at) === archived.value))

async function load() {
  colleges.value = await request(base)
  ready.value = true
}
function edit(college) {
  editing.value = college
  name.value = college.name
}
function clearDetails() {
  selected.value = null
  result.value = null
}
function switchList(value) {
  archived.value = value
  editing.value = null
  clearDetails()
}
function save() {
  const id = editing.value.id
  run(async () => {
    const saved = await request(id ? base + '/' + id : base, {
      method: id ? 'PATCH' : 'POST', body: {name: name.value.trim()}
    })
    if (selected.value?.id === id) selected.value = saved
    editing.value = null
    await load()
  }, id ? '已保存学院名称' : '已新增学院')
}
function remove(college) {
  if (!window.confirm('删除“' + college.name + '”？学院将从可选列表移除，原有学生和教室关联会保留。')) return
  run(async () => {
    await request(base + '/' + college.id, {method:'DELETE'})
    clearDetails()
    editing.value = null
    await load()
  }, '学院已删除')
}
function show(college, kind = 'students', page = 1) {
  run(async () => {
    selected.value = college
    tab.value = kind
    result.value = null
    const url = kind === 'students' ? base + '/' + college.id + '/students?page=' + page :
      '/api/d2/classrooms?' + new URLSearchParams({college_id:college.id, page, page_size:20})
    result.value = await request(url)
  })
}
onMounted(() => run(load))
</script>

<template>
  <main class="colleges">
    <h1>学院管理</h1>
    <p v-if="error" role="alert">{{ error }} <button v-if="!ready" @click="run(load)">重试</button></p>
    <p v-if="success" role="status">{{ success }}</p>
    <p v-if="pending" role="status">正在处理…</p>
    <fieldset v-if="ready" :disabled="pending">
      <section>
        <header><h2>学院列表</h2><button class="primary" @click="switchList(false); edit({name:''})">新增学院</button></header>
        <label>显示 <select :value="archived ? 'deleted' : 'current'" @change="switchList($event.target.value === 'deleted')"><option value="current">当前学院</option><option value="deleted">已删除学院</option></select></label>
        <form v-if="editing" @submit.prevent="save">
          <label>{{ editing.id ? '修改学院名称' : '新学院名称' }} <input v-model="name" required maxlength="100"></label>
          <button class="primary" :disabled="!name.trim()">保存</button><button type="button" @click="editing=null">取消</button>
        </form>
        <p v-if="!visible.length">{{ archived ? '没有已删除的学院。' : '暂无学院。' }}</p>
        <ul><li v-for="college in visible" :key="college.id">
          <span><strong>{{ college.name }}</strong> <small>编号 {{ college.id }}</small></span>
          <span><button @click="show(college)">查看学生和教室</button>
            <template v-if="!archived"><button @click="edit(college)">修改</button><button class="danger" @click="remove(college)">删除</button></template>
          </span>
        </li></ul>
      </section>
      <section v-if="selected">
        <h2>{{ selected.name }}</h2>
        <button :aria-pressed="tab==='students'" @click="show(selected,'students')">学生</button>
        <button :aria-pressed="tab==='rooms'" @click="show(selected,'rooms')">教室</button>
        <template v-if="result">
          <p>共 {{ result.total }} {{ tab==='students' ? '名学生' : '间教室' }}</p>
          <table v-if="result.items.length && tab==='students'"><thead><tr><th>学生账号</th><th>昵称</th></tr></thead><tbody><tr v-for="u in result.items" :key="u.id"><td>{{ u.username }}</td><td>{{ u.nickname || '—' }}</td></tr></tbody></table>
          <table v-if="result.items.length && tab==='rooms'"><thead><tr><th>教学楼</th><th>房间号</th><th>容量</th></tr></thead><tbody><tr v-for="r in result.items" :key="r.id"><td>{{ r.building }}</td><td>{{ r.room_number }}</td><td>{{ r.capacity }}</td></tr></tbody></table>
          <footer v-if="result.total>20"><button :disabled="result.page<=1" @click="show(selected,tab,result.page-1)">上一页</button> 第 {{ result.page }} 页 <button :disabled="result.page*20>=result.total" @click="show(selected,tab,result.page+1)">下一页</button></footer>
        </template>
      </section>
    </fieldset>
  </main>
</template>

<style scoped>
.colleges{max-width:980px}fieldset{padding:0;border:0;min-width:0}section{background:#fff;border:1px solid var(--line);border-radius:14px;padding:22px;margin:16px 0}header,li,form{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}form{justify-content:flex-start;margin:16px 0}h2{font-size:19px}ul{padding:0}li{padding:12px 0;border-bottom:1px solid var(--line)}small{color:#607069}button,input,select{padding:8px 12px;border:1px solid #bfcfc6;border-radius:8px;background:white;color:inherit}button{margin:3px}button.primary,button[aria-pressed=true]{background:var(--green);color:white}.danger,[role=alert]{color:#962b23}table{width:100%;border-collapse:collapse}td,th{text-align:left;padding:9px;border-bottom:1px solid var(--line)}footer{margin-top:12px}
</style>
