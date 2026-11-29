<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <div class="toolbar-left">
          <span class="text-secondary">{{ t('page.workflow.delegate.hint') }}</span>
        </div>
        <div class="toolbar-right">
          <el-button v-hasPerm="'platform:workflow:delegate:add'" type="primary" :icon="Plus" @click="openAdd">
            {{ t('page.workflow.delegate.add') }}
          </el-button>
          <el-button :icon="Refresh" @click="loadList">{{ t('common.refresh') }}</el-button>
        </div>
      </div>

      <el-table v-loading="loading" :data="rows" border stripe row-key="delegateId">
        <el-table-column :label="t('page.workflow.delegate.delegator')" min-width="140">
          <template #default="{ row }">
            {{ row.delegatorName || row.delegatorId }}
            <el-tag v-if="row.role === 'agent'" size="small" type="info" effect="plain">
              {{ t('page.workflow.delegate.asAgent') }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="delegateUserName" :label="t('page.workflow.delegate.delegateUser')" min-width="140">
          <template #default="{ row }">{{ row.delegateUserName || row.delegateUserId }}</template>
        </el-table-column>
        <el-table-column :label="t('page.workflow.delegate.period')" min-width="220">
          <template #default="{ row }">{{ row.startTime }} ~ {{ row.endTime }}</template>
        </el-table-column>
        <el-table-column :label="t('page.workflow.delegate.scope')" min-width="140">
          <template #default="{ row }">
            {{ row.processKey ? row.processName || row.processKey : t('page.workflow.delegate.allProcess') }}
          </template>
        </el-table-column>
        <el-table-column :label="t('common.status')" width="110" align="center">
          <template #default="{ row }">
            <el-tag v-if="row.status === '1'" type="info" size="small" effect="plain">
              {{ t('page.workflow.delegate.disabled') }}
            </el-tag>
            <el-tag v-else-if="row.active" type="success" size="small" effect="plain">
              {{ t('page.workflow.delegate.active') }}
            </el-tag>
            <el-tag v-else type="warning" size="small" effect="plain">
              {{ t('page.workflow.delegate.pending') }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="remark" :label="t('page.workflow.remark')" min-width="150">
          <template #default="{ row }">{{ row.remark || '-' }}</template>
        </el-table-column>
        <el-table-column :label="t('common.operation')" width="210" fixed="right">
          <template #default="{ row }">
            <template v-if="row.role === 'owner'">
              <el-button v-hasPerm="'platform:workflow:delegate:edit'" link type="primary" @click="openEdit(row)">
                {{ t('common.edit') }}
              </el-button>
              <el-button
                v-hasPerm="'platform:workflow:delegate:status'"
                link
                :type="row.status === '0' ? 'warning' : 'success'"
                @click="toggleStatus(row)"
              >
                {{ row.status === '0' ? t('page.workflow.delegate.disable') : t('page.workflow.delegate.enable') }}
              </el-button>
              <el-button v-hasPerm="'platform:workflow:delegate:remove'" link type="danger" @click="handleDelete(row)">
                {{ t('common.delete') }}
              </el-button>
            </template>
            <span v-else class="text-secondary">{{ t('page.workflow.delegate.managedByOwner') }}</span>
          </template>
        </el-table-column>
      </el-table>

      <div v-if="!loading && !rows.length" class="empty-hint">{{ t('page.workflow.delegate.empty') }}</div>
    </div>

    <el-dialog
      v-model="dialogVisible"
      :title="isEdit ? t('page.workflow.delegate.edit') : t('page.workflow.delegate.add')"
      width="520px"
      append-to-body
      destroy-on-close
    >
      <el-form ref="formRef" :model="form" :rules="rules" label-width="100px">
        <el-form-item :label="t('page.workflow.delegate.delegateUser')" prop="delegateUserId">
          <el-select v-model="form.delegateUserId" filterable style="width: 100%" :placeholder="t('page.workflow.delegate.userPlaceholder')">
            <el-option
              v-for="user in users"
              :key="user.userId"
              :label="user.nickname ? `${user.nickname}（${user.username}）` : user.username"
              :value="user.userId"
            />
          </el-select>
        </el-form-item>
        <el-form-item :label="t('page.workflow.delegate.period')" prop="range">
          <el-date-picker
            v-model="form.range"
            type="datetimerange"
            value-format="YYYY-MM-DD HH:mm:ss"
            :start-placeholder="t('page.workflow.delegate.startTime')"
            :end-placeholder="t('page.workflow.delegate.endTime')"
            style="width: 100%"
          />
        </el-form-item>
        <el-form-item :label="t('page.workflow.delegate.scope')">
          <el-select v-model="form.processKey" clearable style="width: 100%" :placeholder="t('page.workflow.delegate.allProcess')">
            <el-option
              v-for="item in processes"
              :key="item.processKey"
              :label="item.name"
              :value="item.processKey"
            />
          </el-select>
        </el-form-item>
        <el-form-item :label="t('page.workflow.remark')">
          <el-input v-model="form.remark" maxlength="255" />
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="dialogVisible = false">{{ t('common.cancel') }}</el-button>
          <el-button type="primary" :loading="saving" @click="submitForm">{{ t('common.save') }}</el-button>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Plus, Refresh } from '@element-plus/icons-vue'
import {
  addDelegate,
  changeDelegateStatus,
  listDelegates,
  listProcessDefs,
  removeDelegate,
  updateDelegate
} from '@/api/workflow'
import { listUsers } from '@/api/user'

/**
 * 委托设置：请假期间把审批交给别人。
 *
 * <p>委托不是把任务转走：委托人自己仍能看到；代理人办理时任务 assignee 改为代理人，
 * 意见里留“代 X 办理”。同一时段只允许一条启用规则。</p>
 */
const { t } = useI18n()

const loading = ref(false)
const rows = ref([])
const users = ref([])
const processes = ref([])

async function loadList() {
  loading.value = true
  try {
    rows.value = (await listDelegates()) || []
  } finally {
    loading.value = false
  }
}

onMounted(async () => {
  loadList()
  const userData = await listUsers({ pageNum: 1, pageSize: 200 })
  users.value = userData?.records || []
  const processData = await listProcessDefs({ pageNum: 1, pageSize: 100 })
  processes.value = (processData?.records || []).filter((item) => item.status === '0')
})

/* ==================== 新增 / 编辑 ==================== */
const dialogVisible = ref(false)
const saving = ref(false)
const isEdit = ref(false)
const editingId = ref(null)
const formRef = ref(null)

const emptyForm = () => ({ delegateUserId: null, range: [], processKey: '', remark: '' })
const form = reactive(emptyForm())

const rules = {
  delegateUserId: [{ required: true, message: t('page.workflow.delegate.userRequired'), trigger: 'change' }],
  range: [{ required: true, message: t('page.workflow.delegate.rangeRequired'), trigger: 'change' }]
}

function openAdd() {
  isEdit.value = false
  editingId.value = null
  Object.assign(form, emptyForm())
  dialogVisible.value = true
}

function openEdit(row) {
  isEdit.value = true
  editingId.value = row.delegateId
  Object.assign(form, {
    delegateUserId: row.delegateUserId,
    range: [row.startTime, row.endTime],
    processKey: row.processKey || '',
    remark: row.remark || ''
  })
  dialogVisible.value = true
}

async function submitForm() {
  if (!formRef.value) return
  await formRef.value.validate()
  if (!form.range || form.range.length !== 2) {
    ElMessage.warning(t('page.workflow.delegate.rangeRequired'))
    return
  }
  saving.value = true
  try {
    const payload = {
      delegateUserId: form.delegateUserId,
      startTime: form.range[0],
      endTime: form.range[1],
      processKey: form.processKey || null,
      remark: form.remark
    }
    if (isEdit.value) {
      await updateDelegate(editingId.value, payload)
    } else {
      await addDelegate(payload)
    }
    ElMessage.success(t('common.saveSuccess'))
    dialogVisible.value = false
    loadList()
  } finally {
    saving.value = false
  }
}

async function toggleStatus(row) {
  const next = row.status === '0' ? '1' : '0'
  await changeDelegateStatus(row.delegateId, next)
  ElMessage.success(t('common.updateSuccess'))
  loadList()
}

async function handleDelete(row) {
  await ElMessageBox.confirm(
    t('page.workflow.delegate.deleteConfirm', { name: row.delegateUserName || row.delegateUserId }),
    t('common.deleteTitle'),
    { type: 'warning' }
  )
  await removeDelegate(row.delegateId)
  ElMessage.success(t('common.deleteSuccess'))
  loadList()
}
</script>

<style scoped>
.empty-hint {
  padding: 32px 0;
  text-align: center;
  color: var(--el-text-color-secondary);
  font-size: 13px;
}
</style>