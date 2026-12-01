<template>
  <div class="page with-tabbar">
    <div class="navbar">
      我的待办
      <span class="nav-right" @click="logout">退出</span>
    </div>

    <div class="scroll">
      <div class="muted" style="margin-bottom: 10px">
        {{ user?.nickname || user?.username || '' }} · 共 {{ total }} 条
      </div>

      <div v-if="loading" class="empty">加载中…</div>
      <div v-else-if="!rows.length" class="empty">没有待办，休息一下</div>

      <div
        v-for="row in rows"
        :key="row.taskId"
        class="card"
        @click="openDetail(row)"
      >
        <div class="row-between">
          <div class="card-title">{{ row.title || '(无标题)' }}</div>
          <span :class="row.claimed === false ? 'tag tag-warn' : 'tag tag-info'">
            {{ row.claimed === false ? '待认领' : '待办理' }}
          </span>
        </div>
        <div class="muted" style="margin-top: 4px">
          {{ row.processName }} · {{ row.taskName }}
        </div>
        <div class="row-between" style="margin-top: 8px">
          <span class="muted">{{ row.initiatorName || '—' }} 发起</span>
          <span class="muted">{{ (row.createTime || '').replace('T', ' ').slice(0, 16) }}</span>
        </div>
        <div v-if="row.candidateLabels && row.candidateLabels.length" class="muted" style="margin-top: 6px">
          候选人：{{ row.candidateLabels.join('、') }}
        </div>
      </div>

      <div v-if="rows.length" style="height: 8px"></div>
    </div>

    <MobileTabbar active="todo" />
    <div v-if="toast" class="toast">{{ toast }}</div>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import MobileTabbar from '../components/MobileTabbar.vue'
import { clearSession, getUser, listTodo } from '../api'

/**
 * 待办列表：只显示当前登录人的任务（指定人 + 候选组）。
 * 点卡片进详情，在详情页办理。
 */
const router = useRouter()
const user = ref(getUser())
const rows = ref([])
const total = ref(0)
const loading = ref(true)
const toast = ref('')

function showToast(text) {
  toast.value = text
  setTimeout(() => (toast.value = ''), 1800)
}

async function load() {
  loading.value = true
  try {
    const data = await listTodo({ pageNum: 1, pageSize: 50 })
    rows.value = data?.records || []
    total.value = data?.total || 0
  } catch (e) {
    showToast(e.message || '加载失败')
  } finally {
    loading.value = false
  }
}

function openDetail(row) {
  router.push({
    path: `/detail/${row.processInstanceId}`,
    query: { taskId: row.taskId, claimed: row.claimed === false ? '0' : '1' }
  })
}

function logout() {
  clearSession()
  router.replace('/login')
}

onMounted(load)
</script>