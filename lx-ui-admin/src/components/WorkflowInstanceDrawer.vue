<template>
  <el-drawer v-model="visible" :title="t('page.workflow.detailTitle')" size="560px" append-to-body destroy-on-close>
    <div v-loading="loading" class="wf-detail">
      <el-descriptions :column="1" border size="small">
        <el-descriptions-item :label="t('page.workflow.title')">{{ detail.title || '-' }}</el-descriptions-item>
        <el-descriptions-item :label="t('page.workflow.processName')">{{ detail.processName || '-' }}</el-descriptions-item>
        <el-descriptions-item :label="t('page.workflow.initiator')">{{ detail.initiatorName || detail.initiator || '-' }}</el-descriptions-item>
        <el-descriptions-item :label="t('common.status')">
          <el-tag :type="statusType(detail.status)" size="small" effect="plain">{{ statusText(detail.status) }}</el-tag>
        </el-descriptions-item>
        <el-descriptions-item :label="t('page.workflow.startTime')">{{ detail.startTime || '-' }}</el-descriptions-item>
        <el-descriptions-item :label="t('page.workflow.endTime')">{{ detail.endTime || '-' }}</el-descriptions-item>
        <el-descriptions-item v-if="detail.remark" :label="t('page.workflow.remark')">{{ detail.remark }}</el-descriptions-item>
      </el-descriptions>

      <template v-if="instanceForm">
        <div class="wf-timeline-title">{{ instanceFormTitle }}</div>
        <WorkflowFormRenderer
          :schema="instanceForm.schema"
          :model-value="instanceForm.data"
          readonly
          :user-names="detail.assigneeNames || {}"
        />
      </template>

      <template v-if="detail.opinions && detail.opinions.length">
        <div class="wf-timeline-title">{{ t('page.workflow.opinions') }}</div>
        <div v-for="group in detail.opinions" :key="group.taskDefinitionKey" class="opinion-group">
          <div class="opinion-head">
            <span class="opinion-node">{{ group.nodeName }}</span>
            <el-tag size="small" :type="group.completed === group.total ? 'success' : 'info'" effect="plain">
              {{ group.completed }}/{{ group.total }}
            </el-tag>
          </div>
          <div v-for="(item, index) in group.items" :key="index" class="opinion-item">
            <div class="opinion-row">
              <span class="opinion-who">{{ item.assigneeName || item.assignee || '-' }}</span>
              <el-tag size="small" :type="actionType(item.action)" effect="plain">{{ actionText(item.action) }}</el-tag>
              <span class="opinion-time">{{ item.time }}</span>
            </div>
            <div v-if="item.comment" class="wf-comment">{{ item.comment }}</div>
          </div>
        </div>
      </template>

      <div class="wf-timeline-title">{{ t('page.workflow.timeline') }}</div>
      <el-timeline>
        <el-timeline-item
          v-for="(item, index) in detail.timeline"
          :key="index"
          :timestamp="item.time || ''"
          placement="top"
          :type="actionType(item.action)"
        >
          <div class="wf-node">
            <span class="wf-node-name">{{ item.nodeName }}</span>
            <el-tag size="small" :type="actionType(item.action)" effect="plain">{{ actionText(item.action) }}</el-tag>
            <span v-if="item.assigneeName" class="text-secondary">{{ item.assigneeName }}</span>
          </div>
          <div v-if="item.comment" class="wf-comment">{{ item.comment }}</div>
        </el-timeline-item>
      </el-timeline>
    </div>
  </el-drawer>
</template>

<script setup>
import { computed, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { getInstance, getInstanceForm } from '@/api/workflow'
import WorkflowFormRenderer from '@/components/WorkflowFormRenderer.vue'

/**
 * 流程详情抽屉：表单快照 + 发起信息 + 时间线。
 *
 * <p>表单按实例快照只读渲染，不读当前表单定义——历史单不会“换脸”。</p>
 */
const props = defineProps({
  modelValue: { type: Boolean, default: false },
  processInstanceId: { type: String, default: '' }
})
const emit = defineEmits(['update:modelValue'])

const { t } = useI18n()
const visible = computed({
  get: () => props.modelValue,
  set: (value) => emit('update:modelValue', value)
})

const loading = ref(false)
const detail = ref({})
const instanceForm = ref(null)

const instanceFormTitle = computed(() =>
  t('page.workflow.form.instanceTitle', { name: detail.value?.processName || '', version: instanceForm.value?.formVersion })
)

watch(
  () => [props.modelValue, props.processInstanceId],
  async ([open, id]) => {
    if (!open || !id) return
    loading.value = true
    try {
      const [detailData, formData] = await Promise.all([getInstance(id), getInstanceForm(id)])
      detail.value = detailData || {}
      instanceForm.value = formData || null
    } finally {
      loading.value = false
    }
  }
)

const statusText = (status) => {
  const map = {
    running: t('page.workflow.statusRunning'),
    completed: t('page.workflow.statusCompleted'),
    rejected: t('page.workflow.statusRejected'),
    canceled: t('page.workflow.statusCanceled')
  }
  return map[status] || status || '-'
}

const statusType = (status) => {
  const map = { running: 'primary', completed: 'success', rejected: 'danger', canceled: 'info' }
  return map[status] || 'info'
}

const actionText = (action) => {
  const map = {
    发起: t('page.workflow.actionStart'),
    同意: t('page.workflow.actionApprove'),
    驳回: t('page.workflow.actionReject'),
    撤回: t('page.workflow.actionWithdraw'),
    待办理: t('page.workflow.actionPending'),
    未办理: t('page.workflow.actionUnhandled'),
    退回: t('page.workflow.actionReturn')
  }
  return map[action] || action
}

const actionType = (action) => {
  const map = { 发起: 'info', 同意: 'success', 驳回: 'danger', 撤回: 'warning', 待办理: 'primary', 未办理: 'info', 退回: 'warning' }
  return map[action] || 'info'
}
</script>

<style scoped>
.wf-detail {
  min-height: 200px;
}

.wf-timeline-title {
  margin: 20px 0 12px;
  font-weight: 600;
}

.wf-node {
  display: flex;
  align-items: center;
  gap: 8px;
}

.wf-node-name {
  font-weight: 500;
}

.opinion-group {
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 6px;
  padding: 8px 10px;
  margin-bottom: 10px;
}

.opinion-head {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 6px;
}

.opinion-node {
  font-weight: 600;
}

.opinion-item {
  padding: 4px 0 4px 10px;
  border-left: 2px solid var(--el-border-color-lighter);
}

.opinion-row {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
}

.opinion-who {
  font-weight: 500;
}

.opinion-time {
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.wf-comment {
  margin-top: 6px;
  padding: 6px 10px;
  background: var(--el-fill-color-light);
  border-radius: 4px;
  font-size: 13px;
  color: var(--el-text-color-regular);
}
</style>