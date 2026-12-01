<template>
  <div class="page with-tabbar">
    <div class="navbar">
      我的已办
      <span class="nav-right" @click="logout">退出</span>
    </div>

    <div class="scroll">
      <div class="muted" style="margin-bottom: 10px">共 {{ total }} 条</div>

      <div v-if="loading" class="empty">加载中…</div>
      <div v-else-if="!rows.length" class="empty">还没有办过的任务</div>

      <div v-for="row in rows" :key="row.taskId" class="card" @click="openDetail(row)">
        <div class="row-between">
          <div class="card-title">{{ row.title || '(无标题)' }}</div>
          <span class="tag tag-success">已办</span>
        </div>
        <div class="muted" style="margin-top: 4px">
          {{ row.processName }} · {{ row.taskName }}
        </div>
        <div class="row-between" style="margin-top: 8px">
          <span class="muted">{{ row.initiatorName || '—' }} 发起</span>
          <span class="muted">{{ pretty(row.endTime) }}</span>
        </div>
        <div v-if="row.comment" class="comment">{{ row.comment }}</div>
      </div>

      <div style="height: 8px"></div>
    </div>

    <MobileTabbar active="done" />
    <div v-if="toast" class="toast">{{ toast }}</div>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import MobileTabbar from '../components/MobileTabbar.vue'
import { clearSession, listDone } from '../api'

/**
 * 已办：只读列表，点进去复用详情页（没有 taskId，所以不显示办理按钮）。
 */
const router = useRouter()
const rows = ref([])
const total = ref(0)
const loading = ref(true)
const toast = ref('')

function showToast(text) {
  toast.value = text
  setTimeout(() => (toast.value = ''), 1800)
}

function pretty(value) {
  return value ? String(value).replace('T', ' ').slice(0, 16) : '—'
}

async function load() {
  loading.value = true
  try {
    const data = await listDone({ pageNum: 1, pageSize: 50 })
    rows.value = data?.records || []
    total.value = data?.total || 0
  } catch (e) {
    showToast(e.message || '加载失败')
  } finally {
    loading.value = false
  }
}

function openDetail(row) {
  router.push({ path: `/detail/${row.processInstanceId}`, query: { from: 'done' } })
}

function logout() {
  clearSession()
  router.replace('/login')
}

onMounted(load)
</script>