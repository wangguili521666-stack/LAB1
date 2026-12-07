<script setup>
import ClassroomPicker from '../components/ClassroomPicker.vue'
import { ref, onMounted, computed } from "vue";
import { request } from "../utils/request.js";
const types = ref([]),
  tickets = ref([]),
  detail = ref(null),
  progress = ref([]),
  message = ref(""),
  busy = ref(false),
  me = ref(null);
const workers = ref([]), workerId = ref(''), workersReady = ref(false), workerError = ref('');
function workerName(nickname, username) {
  return nickname && nickname !== username ? `${nickname}（${username}）` : username;
}
const currentWorker = computed(() => {
  const id = detail.value?.assigned_to;
  if (!id) return '尚未派单';
  const person = workers.value.find(w => w.id === id) || (me.value?.id === id ? me.value : null);
  if (person) return workerName(person.nickname, person.username);
  const last = progress.value.findLast(p => p.action_type === 'ASSIGN');
  if (last?.worker_id === id) return workerName(last.worker_nickname, last.worker_username);
  return '维修员 ID ' + id;
});
async function loadWorkers() {
  workerError.value = '';
  workersReady.value = false;
  try {
    workers.value = await request('/api/m3/workers');
    workersReady.value = true;
    if (!workers.value.some(w => w.id === workerId.value)) workerId.value = '';
  } catch (error) { workerError.value = error.message; }
}
const form = ref({
  repair_type_id: "1",
  classroom_id: "",
  location_description: "",
  description: "",
});
const manager = () =>
  (me.value?.roles.includes("SYSTEM_ADMIN")||me.value?.permissions?.includes("repair:manage"));
async function run(fn) {
  if (busy.value) return;
  busy.value = true;
  message.value = "";
  try {
    await fn();
  } catch (e) {
    message.value = e.message;
  } finally {
    busy.value = false;
  }
}
const view = ref('open'), page = ref(1), total = ref(0), loaded = ref(false);
const pageSize = 20;
const labels = {PENDING_ASSIGNMENT:'待派单', ASSIGNED:'待开工', IN_PROGRESS:'维修中',
  PENDING_ACCEPTANCE:'待验收', COMPLETED:'已完成', CANCELLED:'已取消'};

async function load(nextView = view.value, nextPage = page.value) {
  const path = manager() || me.value?.permissions?.includes('repair:work') ? '/api/m3/tickets' : '/api/m3/tickets/me';
  const query = new URLSearchParams({view:nextView, page:nextPage, page_size:pageSize});
  const data = await request(path + '?' + query);
  const last = Math.max(1, Math.ceil(data.total / pageSize));
  if (nextPage > last) return load(nextView,last);
  view.value = nextView;
  page.value = nextPage;
  total.value = data.total;
  tickets.value = data.items;
  loaded.value = true;
  if (!tickets.value.some(t => t.id === detail.value?.id)) {
    detail.value = null;
    progress.value = [];
    workerId.value = '';
  }
}
async function select(t) {
  workerId.value = "";
  const [record, history] = await Promise.all([
    request("/api/m3/tickets/" + t.id),
    request("/api/m3/tickets/" + t.id + "/progress"),
  ]);
  detail.value = record;
  progress.value = history;
}
async function create() {
  await run(async () => {
    const body = { ...form.value };
    if (!body.classroom_id) delete body.classroom_id;
    await request("/api/m3/tickets", { method: "POST", body });
    message.value = "报修已提交";
    await load("open",1);
  });
}
async function act(action) {
  await run(async () => {
    let body = {};
    if (action === "assign") {
      if (!workersReady.value || !workerId.value) return;
      body.worker_id = workerId.value;
    }
    if (action === "progress" || action === "finish") {
      const value = prompt("维修进度说明");
      if (value === null) return;
      body.description = value;
    }
    if (action === "accept") {
      body.accepted = confirm("验收是否通过？确定表示通过，取消表示返工");
      if (!body.accepted) {
        body.comment = prompt("返工原因");
        if (!body.comment) return;
      }
    }
    if (action === "review") {
      body.rating = Number(prompt("评分（1–5）"));
      body.comment = prompt("评价内容") || "";
    }
    await request(`/api/m3/tickets/${detail.value.id}/${action}`, {
      method: "POST",
      body,
    });
    await select(detail.value);
    if (manager()) await loadWorkers();
    await load();
  });
}
onMounted(() =>
  run(async () => {
    me.value = await request("/api/d1/users/me");
    if (manager()) await loadWorkers();
    types.value = await request("/api/m3/repair-types");
    await load();
  }),
);
</script>
<template>
  <main>
    <h1>物业报修</h1>
    <p role="alert">{{ message }}</p>
    <form @submit.prevent="create">
      <h2>提交故障</h2>
      <label
        >故障类型<select v-model="form.repair_type_id">
          <option v-for="t in types" :key="t.id" :value="t.id">
            {{ t.type_name }}
          </option>
        </select></label
      ><ClassroomPicker input-id="repair-classroom" v-model="form.classroom_id" /><label
        >故障位置<input
          required
          maxlength="255"
          v-model="form.location_description" /></label
      ><label
        >故障描述<textarea
          required
          v-model="form.description"
        ></textarea></label
      ><button :disabled="busy">提交报修</button>
    </form>
    <section v-if="manager()">
      <h2>维修员工作量</h2>
      <p>按待开工与维修中的工单总数从少到多排列，待验收单独列出。</p>
      <button :disabled="busy" @click="run(loadWorkers)">刷新工作量</button>
      <p v-if="workerError" role="alert">{{ workerError }}</p>
      <p v-else-if="workersReady && !workers.length">暂无可接单的维修员。</p>
      <table v-if="workersReady && workers.length"><thead><tr><th>维修员（账号）</th><th>待开工</th><th>维修中</th><th>待验收</th></tr></thead>
        <tbody><tr v-for="w in workers" :key="w.id"><td>{{ w.nickname || w.username }}（{{ w.username }}）</td><td>{{ w.assigned }}</td><td>{{ w.working }}</td><td>{{ w.awaiting }}</td></tr></tbody>
      </table>
    </section>
    <section>
      <h2>工单记录</h2>
      <div class="ticket-views" role="group" aria-label="工单视图">
        <button :aria-pressed="view==='open'" :disabled="busy" @click="run(() => load('open',1))">未完成工单</button>
        <button :aria-pressed="view==='history'" :disabled="busy" @click="run(() => load('history',1))">历史工单记录</button>
        <button :disabled="busy" @click="run(load)">刷新</button>
      </div>
      <p v-if="loaded && !tickets.length">{{ view==='open' ? '暂无未完成工单' : '暂无历史工单' }}</p>
      <article v-for="t in tickets" :key="t.id">
        <button :disabled="busy" @click="run(() => select(t))">
          {{ t.location_description }} · {{ labels[t.status] || t.status }}
        </button>
      </article>
      <div v-if="total>pageSize">
        <button :disabled="busy || page<=1" @click="run(() => load(view,page-1))">上一页</button>
        第 {{ page }} / {{ Math.ceil(total/pageSize) }} 页，共 {{ total }} 单
        <button :disabled="busy || page*pageSize>=total" @click="run(() => load(view,page+1))">下一页</button>
      </div>
    </section>
    <section v-if="detail">
      <h2>工单详情</h2>
      <p>{{ detail.description }}</p>
      <p><strong>当前负责人：</strong>{{ currentWorker }}</p>
      <p>
        状态：{{ labels[detail.status] || detail.status }} · 优先级：{{ detail.priority }} ·
        同步待处理：{{ Boolean(detail.sync_pending) }}
      </p>
      <template v-if="!busy"
        >
        <div v-if="manager() && ['PENDING_ASSIGNMENT','ASSIGNED'].includes(detail.status)">
          <label>选择维修员<select v-model="workerId" :disabled="!workersReady">
            <option value="">请选择维修员</option>
            <option v-for="w in workers" :key="w.id" :value="w.id" :disabled="w.id===detail.assigned_to">
              {{ w.nickname || w.username }}（{{ w.username }}） · 在手 {{ w.workload }} 单{{ w.id===detail.assigned_to ? ' · 当前负责人' : '' }}
            </option>
          </select></label>
          <button :disabled="!workersReady || !workerId" @click="act('assign')">{{ detail.status==='ASSIGNED' ? '确认改派' : '确认派单' }}</button>
        </div>
        <template v-if="detail.assigned_to === me?.id"
          ><button v-if="detail.status === 'ASSIGNED'" @click="act('start')">
            开始维修</button
          ><template v-if="detail.status === 'IN_PROGRESS'"
            ><button @click="act('progress')">更新进度</button
            ><button @click="act('finish')">提交完工</button></template
          ></template
        ><template v-if="detail.reporter_id === me?.id"
          ><button
            v-if="detail.status === 'PENDING_ACCEPTANCE'"
            @click="act('accept')"
          >
            验收</button
          ><button v-if="detail.status === 'COMPLETED'" @click="act('review')">
            评价</button
          ><button
            v-if="detail.status === 'PENDING_ASSIGNMENT'"
            @click="act('cancel')"
          >
            取消报修
          </button></template
        ></template
      >
      <ol>
        <li v-for="p in progress" :key="p.id">
          {{ p.created_at }} ·
          <template v-if="p.action_type === 'ASSIGN'">
            {{ p.old_status === 'ASSIGNED' ? '改派' : '派单' }} ·
            {{ p.worker_id ? '派给 ' + workerName(p.worker_nickname, p.worker_username) : '历史记录未保存接单人' }}
          </template>
          <template v-else>{{ p.action_type }}</template>
          <span v-if="p.description"> · {{ p.description }}</span>
        </li>
      </ol>
    </section>
  </main>
</template>
<style scoped>
.ticket-views button[aria-pressed=true]{background:#256653;color:white;border:1px solid #256653;border-radius:6px}
table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:8px;border-bottom:1px solid #ddd}
main {
  max-width: 1000px;
  margin: 24px auto;
}
form,
section {
  padding: 24px;
  margin: 16px 0;
  border: 1px solid #ddd;
  border-radius: 12px;
}
label {
  display: block;
  margin: 12px 0;
}
input,
select,
textarea {
  display: block;
  width: 100%;
  padding: 8px;
}
button {
  margin: 6px;
  padding: 8px 16px;
}
</style>
