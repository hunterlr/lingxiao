<template>
  <el-dialog
    :model-value="modelValue"
    fullscreen
    :close-on-click-modal="false"
    :title="t('page.workflow.simple.title')"
    class="sf-dialog"
    @opened="init"
    @update:model-value="(v) => emit('update:modelValue', v)"
  >
    <div class="sf-wrap">
      <div class="sf-bar">
        <el-input v-model="model.name" class="bar-item" :placeholder="t('page.workflow.simple.name')" />
        <el-input
          v-model="model.processKey"
          class="bar-item"
          :disabled="!!defId"
          :placeholder="t('page.workflow.simple.key')"
        />
        <el-select v-model="model.formKey" class="bar-item" clearable :placeholder="t('page.workflow.simple.form')">
          <el-option
            v-for="item in publishedForms"
            :key="item.formKey"
            :label="`${item.name}（${item.formKey}）`"
            :value="item.formKey"
          />
        </el-select>
        <el-select v-model="model.categoryKey" class="bar-item bar-item--sm" :placeholder="t('page.workflow.category')">
          <el-option v-for="item in categories" :key="item.categoryKey" :label="item.name" :value="item.categoryKey" />
        </el-select>
        <div class="bar-spacer" />
        <el-button type="primary" :loading="saving" @click="save">
          {{ t('page.workflow.simple.save') }}
        </el-button>
      </div>

      <div class="sf-hint">
        <span>{{ t('page.workflow.simple.hint') }}</span>
        <span class="sf-hint__key">{{ t('page.workflow.simple.keyTip') }}</span>
      </div>

      <div class="sf-canvas">
        <div class="sf-column">
          <div class="sf-terminal">
            <span class="sf-terminal__dot sf-terminal__dot--start" />
            {{ t('page.workflow.simple.start') }}
          </div>
          <div class="sf-line" />

          <SimpleFlowNodes :nodes="model.nodes" :fields="fields" @edit="openEdit" />

          <div class="sf-line" />
          <div class="sf-terminal">
            <span class="sf-terminal__dot sf-terminal__dot--end" />
            {{ t('page.workflow.simple.end') }}
          </div>
        </div>
      </div>
    </div>

    <el-drawer v-model="drawerVisible" :title="drawerTitle" size="420px" append-to-body>
      <el-form v-if="editing" label-position="top">
        <el-form-item :label="t('page.workflow.simple.nodeName')">
          <el-input v-model="editing.name" :placeholder="t('page.workflow.simple.nodeNamePlaceholder')" maxlength="30" />
        </el-form-item>

        <template v-if="editing.type === 'approver'">
          <el-form-item :label="t('page.workflow.designer.strategy')">
            <el-select v-model="editing.strategy" style="width: 100%">
              <el-option v-for="item in strategies" :key="item.value" :label="t(item.labelKey)" :value="item.value" />
            </el-select>
          </el-form-item>
          <el-form-item :label="valueLabel">
            <el-select
              v-if="editing.strategy === 'initiator' && userFields.length"
              v-model="editing.value"
              style="width: 100%"
              :placeholder="t('page.workflow.simple.pickUserField')"
            >
              <el-option v-for="field in userFields" :key="field.key" :label="`${field.label}（${field.key}）`" :value="field.key" />
            </el-select>
            <el-input v-else v-model="editing.value" :placeholder="valuePlaceholder" />
          </el-form-item>
          <div class="sf-note">{{ strategyNote }}</div>
        </template>

        <template v-if="editing.type === 'condition'">
          <div class="sf-branch-editor" v-for="(branch, index) in editing.branches" :key="index">
            <div class="sf-branch-editor__head">
              <el-input v-model="branch.name" size="small" :placeholder="t('page.workflow.simple.branchName')" />
              <el-checkbox v-model="branch.default" @change="(v) => onDefaultChange(index, v)">
                {{ t('page.workflow.simple.branchDefault') }}
              </el-checkbox>
              <el-button
                link
                type="danger"
                :disabled="editing.branches.length <= 2"
                @click="removeBranch(index)"
              >
                {{ t('common.delete') }}
              </el-button>
            </div>
            <div v-if="!branch.default" class="sf-branch-editor__cond">
              <el-select v-model="branch.field" size="small" :placeholder="t('page.workflow.simple.branchField')">
                <el-option
                  v-for="field in fields"
                  :key="field.key"
                  :label="`${field.label}（${field.key}）`"
                  :value="field.key"
                />
              </el-select>
              <el-select v-model="branch.operator" size="small" style="width: 84px">
                <el-option v-for="op in operatorOptions(branch.field)" :key="op" :label="op" :value="op" />
              </el-select>
              <el-input v-model="branch.value" size="small" :placeholder="t('page.workflow.simple.branchValue')" />
            </div>
            <div v-else class="sf-note">{{ t('page.workflow.simple.defaultHint') }}</div>
          </div>
          <el-button link type="primary" @click="addBranch">{{ t('page.workflow.simple.addBranch') }}</el-button>
        </template>
      </el-form>

      <template #footer>
        <div class="dialog-footer">
          <el-button @click="drawerVisible = false">{{ t('common.close') }}</el-button>
          <el-button type="primary" @click="closeDrawer">{{ t('common.confirm') }}</el-button>
        </div>
      </template>
    </el-drawer>
  </el-dialog>
</template>

<script setup>
import { computed, reactive, ref } from 'vue'
import { ElMessage } from 'element-plus'
import { useI18n } from 'vue-i18n'
import {
  getForm,
  getSimpleProcess,
  listForms,
  listProcessCategories,
  saveSimpleProcess
} from '@/api/workflow'
import SimpleFlowNodes from '@/components/SimpleFlowNodes.vue'

const props = defineProps({
  modelValue: { type: Boolean, default: false },
  defId: { type: [String, Number], default: null }
})
const emit = defineEmits(['update:modelValue', 'saved'])
const { t } = useI18n()

const strategies = [
  { value: 'user', labelKey: 'page.workflow.designer.strategyUser' },
  { value: 'initiator', labelKey: 'page.workflow.designer.strategyInitiator' },
  { value: 'role', labelKey: 'page.workflow.designer.strategyRole' },
  { value: 'dept', labelKey: 'page.workflow.designer.strategyDept' },
  { value: 'deptLeader', labelKey: 'page.workflow.designer.strategyDeptLeader' },
  { value: 'post', labelKey: 'page.workflow.designer.strategyPost' },
  { value: 'expression', labelKey: 'page.workflow.designer.strategyExpression' }
]

const GROUP_STRATEGIES = ['role', 'dept', 'deptLeader', 'post']

const model = reactive({ processKey: '', name: '', formKey: '', categoryKey: 'common', remark: '', nodes: [] })
const publishedForms = ref([])
const categories = ref([])
const fields = ref([])
const saving = ref(false)
const drawerVisible = ref(false)
const editing = ref(null)

const userFields = computed(() => fields.value.filter((field) => field.type === 'user'))

const drawerTitle = computed(() => {
  if (!editing.value) return ''
  return editing.value.type === 'approver'
    ? t('page.workflow.simple.approver')
    : t('page.workflow.simple.condition')
})

const valueLabel = computed(() => {
  if (!editing.value) return ''
  const strategy = editing.value.strategy
  if (strategy === 'initiator') return t('page.workflow.designer.variableName')
  if (strategy === 'expression') return t('page.workflow.designer.expression')
  if (GROUP_STRATEGIES.includes(strategy)) return t('page.workflow.designer.strategyId')
  return t('page.workflow.designer.userId')
})

const valuePlaceholder = computed(() => {
  switch (editing.value?.strategy) {
    case 'user':
      return '1'
    case 'initiator':
      return 'approver'
    case 'expression':
      return '${groupExpr}'
    case 'deptLeader':
      return '12'
    default:
      return '1'
  }
})

const strategyNote = computed(() => {
  switch (editing.value?.strategy) {
    case 'initiator':
      return t('page.workflow.simple.noteInitiator')
    case 'deptLeader':
      return t('page.workflow.simple.noteDeptLeader')
    case 'expression':
      return t('page.workflow.simple.noteExpression')
    default:
      return ''
  }
})

function resetModel() {
  model.processKey = ''
  model.name = ''
  model.formKey = ''
  model.categoryKey = 'common'
  model.remark = ''
  model.nodes = [{ type: 'start', name: t('page.workflow.simple.start') }, { type: 'end', name: t('page.workflow.simple.end') }]
  fields.value = []
}

async function init() {
  saving.value = false
  editing.value = null
  drawerVisible.value = false
  resetModel()
  await Promise.all([loadForms(), loadCategories()])
  if (props.defId) {
    try {
      const data = await getSimpleProcess(props.defId)
      Object.assign(model, {
        processKey: data.processKey || '',
        name: data.name || '',
        formKey: data.formKey || '',
        categoryKey: data.categoryKey || 'common',
        remark: data.remark || '',
        nodes: data.nodes || []
      })
      await loadFields(model.formKey)
    } catch (e) {
      emit('update:modelValue', false)
    }
  }
}

async function loadForms() {
  const data = await listForms({ pageNum: 1, pageSize: 100 })
  publishedForms.value = (data?.records || []).filter((item) => item.status === '1')
}

async function loadCategories() {
  categories.value = (await listProcessCategories()) || []
}

async function loadFields(formKey) {
  fields.value = []
  if (!formKey) return
  const form = publishedForms.value.find((item) => item.formKey === formKey)
  if (!form) return
  const detail = await getForm(form.formId)
  fields.value = (detail?.schema?.fields || []).map((field) => ({
    key: field.key,
    label: field.label || field.key,
    type: field.type
  }))
}

function openEdit(node) {
  editing.value = node
  drawerVisible.value = true
}

function closeDrawer() {
  if (editing.value?.type === 'condition') {
    normalizeBranches(editing.value)
  }
  drawerVisible.value = false
}

function normalizeBranches(node) {
  const branches = node.branches || []
  const index = branches.findIndex((branch) => branch.default)
  if (index >= 0 && index !== branches.length - 1) {
    const [target] = branches.splice(index, 1)
    branches.push(target)
  }
}

function normalizeAll(nodes) {
  for (const node of nodes || []) {
    if (node.type !== 'condition') continue
    normalizeBranches(node)
    for (const branch of node.branches || []) normalizeAll(branch.nodes)
  }
}

function onDefaultChange(index, value) {
  if (!value) return
  editing.value.branches.forEach((branch, i) => {
    if (i !== index) branch.default = false
  })
}

function addBranch() {
  if (editing.value.branches.length >= 5) {
    ElMessage.warning(t('page.workflow.simple.branchLimit'))
    return
  }
  editing.value.branches.push({ name: '', default: false, field: '', operator: '>', value: '', nodes: [] })
}

function removeBranch(index) {
  editing.value.branches.splice(index, 1)
}

function operatorOptions(fieldKey) {
  const field = fields.value.find((item) => item.key === fieldKey)
  return field && field.type === 'number'
    ? ['>', '>=', '<', '<=', '==', '!=']
    : ['==', '!=']
}

function countApprovers(nodes) {
  let count = 0
  for (const node of nodes || []) {
    if (node.type === 'approver') count += 1
    if (node.type === 'condition') {
      for (const branch of node.branches || []) {
        count += countApprovers(branch.nodes)
      }
    }
  }
  return count
}

function firstError(nodes) {
  for (const node of nodes || []) {
    if (node.type === 'approver') {
      if (!node.value || !String(node.value).trim()) {
        return t('page.workflow.simple.approverRequired')
      }
    }
    if (node.type === 'condition') {
      const branches = node.branches || []
      if (branches.length < 2) return t('page.workflow.simple.branchNeedTwo')
      if (branches.length > 5) return t('page.workflow.simple.branchLimit')
      const defaults = branches.filter((branch) => branch.default).length
      if (defaults !== 1) return t('page.workflow.simple.branchNeedDefault')
      for (const branch of branches) {
        if (branch.default) continue
        if (!branch.field) return t('page.workflow.simple.fieldRequired')
        if (!branch.value) return t('page.workflow.simple.valueRequired')
        const error = firstError(branch.nodes)
        if (error) return error
      }
      continue
    }
  }
  return ''
}

async function save() {
  if (!model.processKey || !/^[A-Za-z][A-Za-z0-9_]{1,63}$/.test(model.processKey)) {
    ElMessage.warning(t('page.workflow.simple.keyTip'))
    return
  }
  if (!model.name || !model.name.trim()) {
    ElMessage.warning(t('page.workflow.simple.nameRequired'))
    return
  }
  normalizeAll(model.nodes)
  if (!countApprovers(model.nodes)) {
    ElMessage.warning(t('page.workflow.simple.approverRequired'))
    return
  }
  const error = firstError(model.nodes)
  if (error) {
    ElMessage.warning(error)
    return
  }
  saving.value = true
  try {
    const payload = JSON.parse(JSON.stringify(model, (key, value) => (key === '__key' ? undefined : value)))
    const vo = await saveSimpleProcess(payload)
    ElMessage.success(t('page.workflow.simple.saved', { version: vo.processVersion }))
    emit('saved', vo)
    emit('update:modelValue', false)
  } catch (e) {
    // 请求层已经提示过错误
  } finally {
    saving.value = false
  }
}

defineExpose({ init })
</script>

<style scoped>
.sf-wrap {
  display: flex;
  flex-direction: column;
  height: calc(100vh - 110px);
}

.sf-bar {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 0 4px 12px;
}

.bar-item {
  width: 210px;
}

.bar-item--sm {
  width: 140px;
}

.bar-spacer {
  flex: 1;
}

.sf-hint {
  display: flex;
  justify-content: space-between;
  gap: 12px;
  padding: 8px 12px;
  border-radius: 6px;
  background: var(--el-fill-color-light);
  color: var(--el-text-color-secondary);
  font-size: 12px;
  margin-bottom: 12px;
}

.sf-hint__key {
  white-space: nowrap;
}

.sf-canvas {
  flex: 1;
  overflow: auto;
  background: var(--el-bg-color-page);
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 8px;
  padding: 24px 0 40px;
}

.sf-column {
  width: 560px;
  margin: 0 auto;
}

.sf-terminal {
  display: flex;
  align-items: center;
  gap: 8px;
  justify-content: center;
  font-size: 13px;
  color: var(--el-text-color-regular);
}

.sf-terminal__dot {
  width: 10px;
  height: 10px;
  border-radius: 50%;
  border: 2px solid var(--el-color-success);
}

.sf-terminal__dot--end {
  border-color: var(--el-color-danger);
}

.sf-line {
  height: 22px;
  margin: 0 auto;
  width: 1px;
  border-left: 1px dashed var(--el-border-color);
}

.sf-note {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  line-height: 1.6;
}

.sf-branch-editor {
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 6px;
  padding: 10px;
  margin-bottom: 10px;
}

.sf-branch-editor__head {
  display: flex;
  align-items: center;
  gap: 8px;
}

.sf-branch-editor__cond {
  display: grid;
  grid-template-columns: 1fr 84px 1fr;
  gap: 8px;
  margin-top: 8px;
}
</style>