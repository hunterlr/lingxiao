<template>
  <div class="page with-tabbar">
    <div class="navbar">
      我发起的
      <span class="nav-right" @click="logout">退出</span>
    </div>

    <div class="scroll">
      <div class="muted" style="margin-bottom: 10px">共 {{ total }} 条</div>

      <div v-if="loading" class="empty">加载中…</div>
      <div v-else-if="!rows.length" class="empty">还没有发起过流程</div>

      <div v-for="row in rows" :key="row.processInstanceId" class="card" @click="openDetail(row)">
        <div class="row-between">
          <div class="card-title">{{ row.title || '(无标题)' }}</div>
          <span :class="'tag ' + statusClass(row.status)">{{ statusText(row.status) }}</span>
        </div>
        <div class="muted" style="margin-top: 4px">
          {{ row.processName }}
          <template v-if="row.currentTaskName"> · 当前：{{ row.currentTaskName }}</template>
        </div>
        <div class="row-between" style="margin-top: 8px">
          <span class="muted">{{ pretty(row.startTime) }}</span>
          <button
            v-if="row.status === 'running'"
            class="btn-mini"
            :disabled="busyId === row.processInstanceId"
            @click.stop="withdraw(row)"
          >
            撤回
          </button>
        </div>
      </div>

      <div style="height: 8px"></div>
    </div>

    <MobileTabbar active="mine" />
    <div v-if="toast" class="toast">{{ toast }}</div>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import MobileTabbar from '../components/MobileTabbar.vue'
import { clearSession, listMine, withdrawInstance } from '../api'

/**
 * 我发起的：只看自己发起的实例；运行中的可以撤回（与后台同一套规则）。
 */
const router = useRouter()
const rows = ref([])
const total = ref(0)
const loading = ref(true)
const busyId = ref('')
const toast = ref('')

function showToast(text) {
  toast.value = text
  setTimeout(() => (toast.value = ''), 1800)
}

function pretty(value) {
  return value ? String(value).replace('T', ' ').slice(0, 16) : '—'
}

function statusText(status) {
  const map = { running: '审批中', completed: '已完成', rejected: '已驳回', canceled: '已撤回' }
  return map[status] || status || '—'
}

function statusClass(status) {
  const map = {
    running: 'tag tag-info',
    completed: 'tag tag-success',
    rejected: 'tag tag-danger',
    canceled: 'tag'
  }
  return map[status] || 'tag'
}

async function load() {
  loading.value = true
  try {
    const data = await listMine({ pageNum: 1, pageSize: 50 })
    rows.value = data?.records || []
    total.value = data?.total || 0
  } catch (e) {
    showToast(e.message || '加载失败')
  } finally {
    loading.value = false
  }
}

function openDetail(row) {
  router.push({ path: `/detail/${row.processInstanceId}`, query: { from: 'mine' } })
}

async function withdraw(row) {
  if (!window.confirm(`确定撤回「${row.title || '该流程'}」吗？`)) return
  busyId.value = row.processInstanceId
  try {
    await withdrawInstance(row.processInstanceId)
    showToast('已撤回')
    await load()
  } catch (e) {
    showToast(e.message || '撤回失败')
  } finally {
    busyId.value = ''
  }
}

function logout() {
  clearSession()
  router.replace('/login')
}

onMounted(load)
</script>