<template>
  <div class="sf-list">
    <template v-for="(node, index) in visibleNodes" :key="node.__key || index">
      <div class="sf-card" :class="`sf-card--${node.type}`">
        <div class="sf-card__head">
          <span class="sf-card__badge" :class="`sf-card__badge--${node.type}`">
            {{ node.type === 'approver' ? t('page.workflow.simple.approver') : t('page.workflow.simple.condition') }}
          </span>
          <span class="sf-card__name">{{ node.name || t('page.workflow.simple.unnamed') }}</span>
          <span v-if="node.type === 'approver'" class="sf-card__meta">{{ approverText(node) }}</span>
          <span class="sf-card__ops">
            <el-button link type="primary" @click="emit('edit', node)">
              {{ t('common.edit') }}
            </el-button>
            <el-button link type="danger" @click="remove(index)">
              {{ t('common.delete') }}
            </el-button>
          </span>
        </div>

        <div v-if="node.type === 'condition'" class="sf-branches">
          <div v-for="(branch, branchIndex) in node.branches" :key="branchIndex" class="sf-branch">
            <div class="sf-branch__head">
              <span class="sf-branch__name">{{ branch.name || `${t('page.workflow.simple.branch')} ${branchIndex + 1}` }}</span>
              <el-tag v-if="branch.default" size="small" type="info">{{ t('page.workflow.simple.branchDefault') }}</el-tag>
              <span v-else class="sf-branch__cond">{{ branchText(branch) }}</span>
            </div>
            <SimpleFlowNodes
              :nodes="branch.nodes"
              :depth="depth + 1"
              :fields="fields"
              mode="plain"
              @edit="(target) => emit('edit', target)"
            />
          </div>
        </div>
      </div>
      <div class="sf-line" />
    </template>

    <div v-if="depth < 3" class="sf-add">
      <el-button link type="primary" @click="add('approver')">
        {{ t('page.workflow.simple.addApprover') }}
      </el-button>
      <el-button link type="primary" @click="add('condition')">
        {{ t('page.workflow.simple.addCondition') }}
      </el-button>
    </div>
    <div v-else class="sf-depth-tip">{{ t('page.workflow.simple.nestedTip') }}</div>
  </div>
</template>

<script setup>
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

defineOptions({ name: 'SimpleFlowNodes' })

const props = defineProps({
  nodes: { type: Array, required: true },
  depth: { type: Number, default: 1 },
  fields: { type: Array, default: () => [] },
  mode: { type: String, default: 'middle' }
})
const emit = defineEmits(['edit'])
const { t } = useI18n()

/** 顶层列表包含发起 / 结束，只渲染中间部分；分支里渲染全部。 */
const bounds = computed(() => {
  if (props.mode === 'middle' && props.nodes.length >= 2) {
    return { from: 1, to: props.nodes.length - 1 }
  }
  return { from: 0, to: props.nodes.length }
})

const visibleNodes = computed(() => props.nodes.slice(bounds.value.from, bounds.value.to))

const strategies = [
  { value: 'user', labelKey: 'page.workflow.designer.strategyUser' },
  { value: 'initiator', labelKey: 'page.workflow.designer.strategyInitiator' },
  { value: 'role', labelKey: 'page.workflow.designer.strategyRole' },
  { value: 'dept', labelKey: 'page.workflow.designer.strategyDept' },
  { value: 'deptLeader', labelKey: 'page.workflow.designer.strategyDeptLeader' },
  { value: 'post', labelKey: 'page.workflow.designer.strategyPost' },
  { value: 'expression', labelKey: 'page.workflow.designer.strategyExpression' }
]

function approverText(node) {
  const strategy = strategies.find((item) => item.value === node.strategy)
  const label = strategy ? t(strategy.labelKey) : node.strategy
  return node.value ? `${label}：${node.value}` : label
}

function branchText(branch) {
  if (!branch.field) return t('page.workflow.simple.conditionNoField')
  return `${branch.field} ${branch.operator || ''} ${branch.value || ''}`.trim()
}

function add(type) {
  const node = type === 'approver'
    ? { type: 'approver', name: t('page.workflow.simple.defaultApprover'), strategy: 'user', value: '', __key: seed() }
    : {
        type: 'condition',
        name: t('page.workflow.simple.defaultCondition'),
        __key: seed(),
        branches: [
          { name: `${t('page.workflow.simple.branch')} 1`, default: false, field: '', operator: '>', value: '', nodes: [] },
          { name: t('page.workflow.simple.branchDefault'), default: true, field: '', operator: '>', value: '', nodes: [] }
        ]
      }
  props.nodes.splice(bounds.value.to, 0, node)
}

function remove(index) {
  props.nodes.splice(bounds.value.from + index, 1)
}

let seq = 0
function seed() {
  seq += 1
  return `n${Date.now()}_${seq}`
}
</script>

<style scoped>
.sf-list {
  display: flex;
  flex-direction: column;
  align-items: stretch;
}

.sf-card {
  border: 1px solid var(--el-border-color);
  border-radius: 8px;
  background: var(--el-bg-color);
  padding: 10px 14px;
}

.sf-card--approver {
  border-left: 3px solid var(--el-color-primary);
}

.sf-card--condition {
  border-left: 3px solid var(--el-color-warning);
}

.sf-card__head {
  display: flex;
  align-items: center;
  gap: 8px;
  min-height: 28px;
}

.sf-card__badge {
  font-size: 12px;
  padding: 1px 8px;
  border-radius: 10px;
  background: var(--el-fill-color-light);
  color: var(--el-text-color-secondary);
}

.sf-card__badge--approver {
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
}

.sf-card__badge--condition {
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning);
}

.sf-card__name {
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.sf-card__meta {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.sf-card__ops {
  margin-left: auto;
  display: inline-flex;
  gap: 4px;
}

.sf-line {
  height: 22px;
  margin-left: 50%;
  width: 1px;
  border-left: 1px dashed var(--el-border-color);
}

.sf-branches {
  margin-top: 10px;
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.sf-branch {
  border: 1px dashed var(--el-border-color);
  border-radius: 6px;
  padding: 8px 10px 10px;
  background: var(--el-fill-color-lighter);
}

.sf-branch__head {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  margin-bottom: 6px;
}

.sf-branch__name {
  font-weight: 600;
}

.sf-branch__cond {
  color: var(--el-text-color-secondary);
  font-family: var(--el-font-family-mono, monospace);
}

.sf-add {
  display: flex;
  justify-content: center;
  gap: 8px;
}

.sf-depth-tip {
  text-align: center;
  font-size: 12px;
  color: var(--el-text-color-placeholder);
}
</style>