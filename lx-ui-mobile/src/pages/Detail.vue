<template>
  <div class="page">
    <div class="navbar">
      <span class="nav-left" @click="goBack">返回</span>
      流程详情
    </div>

    <div class="scroll">
      <div v-if="loading" class="empty">加载中…</div>
      <template v-else>
        <div class="card">
          <div class="row-between">
            <div class="card-title">{{ detail.title || '(无标题)' }}</div>
            <span :class="'tag ' + statusClass">{{ statusText }}</span>
          </div>
          <div class="muted" style="margin-top: 4px">{{ detail.processName }}</div>
          <div class="field" style="margin-top: 8px">
            <span class="field-label">发起人</span>
            <span class="field-value">{{ detail.initiatorName || detail.initiator || '—' }}</span>
          </div>
          <div class="field">
            <span class="field-label">发起时间</span>
            <span class="field-value">{{ pretty(detail.startTime) }}</span>
          </div>
          <div v-if="detail.endTime" class="field">
            <span class="field-label">结束时间</span>
            <span class="field-value">{{ pretty(detail.endTime) }}</span>
          </div>
          <div v-if="detail.remark" class="field">
            <span class="field-label">说明</span>
            <span class="field-value">{{ detail.remark }}</span>
          </div>
        </div>

        <template v-if="instanceForm">
          <div class="section-title">表单</div>
          <div class="card">
            <div v-for="field in instanceForm.schema?.fields || []" :key="field.key" class="field">
              <span class="field-label">{{ field.label }}</span>
              <span class="field-value">{{ displayValue(field) }}</span>
            </div>
          </div>
        </template>

        <template v-if="(detail.opinions || []).length">
          <div class="section-title">意见汇总</div>
          <div v-for="group in detail.opinions" :key="group.taskDefinitionKey" class="group">
            <div class="row-between">
              <span style="font-weight: 600">{{ group.nodeName }}</span>
              <span class="tag" :class="group.completed === group.total ? 'tag-success' : 'tag-info'">
                {{ group.completed }}/{{ group.total }}
              </span>
            </div>
            <div v-for="(item, index) in group.items" :key="index" class="opinion-item">
              <div class="row-between">
                <span>{{ item.assigneeName || item.assignee || '—' }}</span>
                <span class="tag" :class="actionClass(item.action)">{{ item.action }}</span>
              </div>
              <div class="muted">{{ pretty(item.time) }}</div>
              <div v-if="item.comment" class="comment">{{ item.comment }}</div>
            </div>
          </div>
        </template>

        <div class="section-title">流程进度</div>
        <div class="card">
          <div v-for="(item, index) in detail.timeline || []" :key="index" class="opinion-item">
            <div class="row-between">
              <span>{{ item.nodeName }}</span>
              <span class="tag" :class="actionClass(item.action)">{{ item.action }}</span>
            </div>
            <div class="muted">
              {{ item.assigneeName || '' }} {{ pretty(item.time) }}
            </div>
            <div v-if="item.comment" class="comment">{{ item.comment }}</div>
          </div>
        </div>
        <div style="height: 8px"></div>
      </template>
    </div>

    <div v-if="actionable" class="bottom-bar">
      <button class="btn btn-plain" :disabled="busy" @click="openSheet">办理</button>
    </div>

    <div v-if="sheetVisible" class="mask" @click.self="sheetVisible = false">
      <div class="sheet">
        <div class="sheet-title">办理意见</div>
        <textarea v-model="comment" class="textarea" maxlength="500" placeholder="写点意见，方便后面的人看懂"></textarea>
        <div class="row" style="margin-top: 12px">
          <button class="btn btn-plain-warn" :disabled="busy" @click="act('return')">退回上一节点</button>
          <button class="btn btn-plain-danger" :disabled="busy" @click="act('reject')">驳回</button>
        </div>
        <button class="btn" style="margin-top: 10px" :disabled="busy" @click="act('complete')">同意</button>
        <button class="btn btn-plain" style="margin-top: 10px" @click="sheetVisible = false">取消</button>
        <div class="muted" style="margin-top: 10px; text-align: center">
          退回会回到上一个节点继续审批；驳回会终止整单。
        </div>
      </div>
    </div>

    <div v-if="toast" class="toast">{{ toast }}</div>
  </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  claimTask,
  completeTask,
  getInstance,
  getInstanceForm,
  rejectTask,
  returnTask
} from '../api'

/**
 * 详情与审批：表单只读 + 意见汇总 + 流程进度，底部一个「办理」。
 *
 * <p>taskId 从列表带过来；候选任务先认领再办理，办理成功回列表。</p>
 */
const route = useRoute()
const router = useRouter()
const processInstanceId = route.params.processInstanceId
const taskId = route.query.taskId || ''
const claimed = route.query.claimed !== '0'
/** 从哪个列表进来的，返回时回到对应标签页（待办 / 我发起 / 已办） */
const from = ['mine', 'done'].includes(route.query.from) ? route.query.from : 'todo'

const loading = ref(true)
const busy = ref(false)
const detail = ref({})
const instanceForm = ref(null)
const sheetVisible = ref(false)
const comment = ref('')
const toast = ref('')

const statusText = computed(() => {
  const map = { running: '审批中', completed: '已完成', rejected: '已驳回', canceled: '已撤回' }
  return map[detail.value.status] || detail.value.status || '—'
})
const statusClass = computed(() => {
  const map = { running: 'tag', completed: 'tag tag-success', rejected: 'tag tag-danger', canceled: 'tag tag-info' }
  return map[detail.value.status] || 'tag'
})
const actionable = computed(() => !!taskId && detail.value.status === 'running')

function showToast(text) {
  toast.value = text
  setTimeout(() => (toast.value = ''), 1800)
}

function pretty(value) {
  return value ? String(value).replace('T', ' ').slice(0, 19) : '—'
}

function actionClass(action) {
  const map = {
    同意: 'tag tag-success',
    驳回: 'tag tag-danger',
    退回: 'tag tag-warn',
    撤回: 'tag tag-warn',
    待办理: 'tag'
  }
  return map[action] || 'tag tag-info'
}

function displayValue(field) {
  const value = instanceForm.value?.data?.[field.key]
  if (value === null || value === undefined || value === '' || (Array.isArray(value) && !value.length)) {
    return '—'
  }
  if (field.type === 'switch') return value ? '是' : '否'
  if (field.type === 'user') {
    const names = detail.value.assigneeNames || {}
    const toName = (id) => names[String(id)] || id
    return Array.isArray(value) ? value.map(toName).join('、') : toName(value)
  }
  if ((field.type === 'select' || field.type === 'radio') && field.options) {
    const option = field.options.find((item) => item.value === value)
    return option ? option.label : value
  }
  return String(value)
}

async function load() {
  loading.value = true
  try {
    const [detailData, formData] = await Promise.all([
      getInstance(processInstanceId),
      getInstanceForm(processInstanceId).catch(() => null)
    ])
    detail.value = detailData || {}
    instanceForm.value = formData || null
  } catch (e) {
    showToast(e.message || '加载失败')
  } finally {
    loading.value = false
  }
}

function openSheet() {
  comment.value = ''
  sheetVisible.value = true
}

async function act(kind) {
  if (!taskId) return
  busy.value = true
  try {
    if (!claimed) {
      await claimTask(taskId)
    }
    if (kind === 'complete') {
      await completeTask(taskId, comment.value)
    } else if (kind === 'reject') {
      await rejectTask(taskId, comment.value)
    } else {
      await returnTask(taskId, comment.value)
    }
    showToast('已提交')
    sheetVisible.value = false
    setTimeout(() => router.replace('/todo'), 600)
  } catch (e) {
    showToast(e.message || '操作失败')
  } finally {
    busy.value = false
  }
}

function goBack() {
  router.replace('/' + from)
}

onMounted(load)
</script>