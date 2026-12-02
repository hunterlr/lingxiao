<template>
  <el-dialog
    :model-value="modelValue"
    fullscreen
    :close-on-click-modal="false"
    :title="t('page.workflow.designer.title')"
    class="wf-designer-dialog"
    @opened="init"
    @closed="destroy"
    @update:model-value="(v) => emit('update:modelValue', v)"
  >
    <div class="wf-designer">
      <div class="wf-designer__bar">
        <el-input v-model="processName" class="bar-item" :placeholder="t('page.workflow.designer.name')" />
        <el-input v-model="processKey" class="bar-item" :disabled="!!defId" :placeholder="t('page.workflow.designer.key')" />
        <div class="bar-spacer" />
        <el-button @click="download">{{ t('page.workflow.designer.download') }}</el-button>
        <el-button type="primary" :loading="saving" @click="save">{{ t('page.workflow.designer.save') }}</el-button>
      </div>

      <div class="wf-designer__body">
        <div ref="canvasRef" class="wf-designer__canvas" />

        <aside class="wf-designer__panel">
          <template v-if="selected">
            <h4>{{ t('page.workflow.designer.selected') }}</h4>
            <el-form label-position="top" size="small">
              <el-form-item :label="t('page.workflow.designer.nodeName')">
                <el-input v-model="nodeForm.name" />
              </el-form-item>
              <template v-if="isUserTask">
                <el-form-item :label="t('page.workflow.designer.strategy')">
                  <el-select v-model="nodeForm.strategy" style="width: 100%">
                    <el-option
                      v-for="item in strategies"
                      :key="item.value"
                      :label="t(item.labelKey)"
                      :value="item.value"
                    />
                  </el-select>
                </el-form-item>
                <el-form-item :label="t(strategyValueLabel)">
                  <el-input v-model="nodeForm.strategyValue" :placeholder="strategyPlaceholder" />
                </el-form-item>
                <el-form-item :label="t('page.workflow.designer.formKey')">
                  <el-input v-model="nodeForm.formKey" />
                </el-form-item>
              </template>
              <el-button type="primary" size="small" @click="applyProps">
                {{ t('page.workflow.designer.apply') }}
              </el-button>
            </el-form>
          </template>
          <el-empty v-else :description="t('page.workflow.designer.hint')" :image-size="70" />
        </aside>
      </div>
    </div>
  </el-dialog>
</template>

<script setup>
import { computed, nextTick, ref } from 'vue'
import { ElMessage } from 'element-plus'
import BpmnModeler from 'bpmn-js/lib/Modeler'
import 'bpmn-js/dist/assets/diagram-js.css'
import 'bpmn-js/dist/assets/bpmn-js.css'
import 'bpmn-js/dist/assets/bpmn-font/css/bpmn.css'
import { getProcessXml, importProcess } from '@/api/workflow'
import { useI18n } from 'vue-i18n'

const props = defineProps({
  modelValue: { type: Boolean, default: false },
  defId: { type: [String, Number], default: null },
  categoryKey: { type: String, default: 'general' }
})
const emit = defineEmits(['update:modelValue', 'saved'])
const { t } = useI18n()

const canvasRef = ref(null)
const processName = ref('')
const processKey = ref('')
const selected = ref(null)
const saving = ref(false)
const nodeForm = ref({ name: '', strategy: 'user', strategyValue: '', formKey: '' })

/** 支持的审批人策略；值会写进 flowable:assignee 或 flowable:candidateGroups。 */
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

const strategyValueLabel = computed(() => {
  if (nodeForm.value.strategy === 'initiator') return 'page.workflow.designer.variableName'
  if (nodeForm.value.strategy === 'expression') return 'page.workflow.designer.expression'
  if (GROUP_STRATEGIES.includes(nodeForm.value.strategy)) return 'page.workflow.designer.strategyId'
  return 'page.workflow.designer.userId'
})

const strategyPlaceholder = computed(() => {
  switch (nodeForm.value.strategy) {
    case 'initiator':
      return 'approver'
    case 'expression':
      return '${groupExpr}'
    case 'role':
      return '1'
    case 'dept':
      return '12'
    case 'deptLeader':
      return '12'
    case 'post':
      return '1'
    default:
      return '1'
  }
})

/** 把已有节点属性反解成策略表单。 */
function parseStrategy(bo) {
  const groups = bo.candidateGroups || ''
  for (const key of ['deptLeader', 'role', 'dept', 'post']) {
    if (groups.startsWith(key + ':')) {
      return { strategy: key, strategyValue: groups.slice(key.length + 1) }
    }
  }
  const assignee = bo.assignee || ''
  const variable = assignee.match(/^\$\{([^}]+)\}$/)
  if (variable) {
    return { strategy: 'initiator', strategyValue: variable[1] }
  }
  if (groups.startsWith('${')) {
    return { strategy: 'expression', strategyValue: groups }
  }
  if (assignee) {
    return { strategy: 'user', strategyValue: assignee }
  }
  return { strategy: 'user', strategyValue: '' }
}
let modeler = null

const isUserTask = computed(() => selected.value && selected.value.type === 'bpmn:UserTask')

/** Flowable 命名空间描述符：没有它，flowable:assignee 这类属性在导出时会被丢掉。 */
const flowableModdle = {
  name: 'Flowable',
  uri: 'http://flowable.org/bpmn',
  prefix: 'flowable',
  xml: { tagAlias: 'lowerCase' },
  types: [
    {
      name: 'UserTask',
      extends: ['bpmn:UserTask'],
      properties: [
        { name: 'assignee', isAttr: true, type: 'String' },
        { name: 'candidateGroups', isAttr: true, type: 'String' },
        { name: 'candidateUsers', isAttr: true, type: 'String' },
        { name: 'formKey', isAttr: true, type: 'String' }
      ]
    },
    {
      name: 'Process',
      extends: ['bpmn:Process'],
      properties: [{ name: 'candidateStarterGroups', isAttr: true, type: 'String' }]
    }
  ]
}

function templateXml(key) {
  return `<?xml version="1.0" encoding="UTF-8"?>
<bpmn:definitions xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xmlns:bpmn="http://www.omg.org/spec/BPMN/20100524/MODEL"
  xmlns:bpmndi="http://www.omg.org/spec/BPMN/20100524/DI"
  xmlns:dc="http://www.omg.org/spec/DD/20100524/DC"
  xmlns:di="http://www.omg.org/spec/DD/20100524/DI"
  xmlns:flowable="http://flowable.org/bpmn"
  id="Definitions_1" targetNamespace="http://lingxiao.com/workflow">
  <bpmn:process id="${key}" name="${t('page.workflow.designer.newProcess')}" isExecutable="true">
    <bpmn:startEvent id="StartEvent_1" name="${t('page.workflow.designer.startEvent')}" />
  </bpmn:process>
  <bpmndi:BPMNDiagram id="BPMNDiagram_1">
    <bpmndi:BPMNPlane id="BPMNPlane_1" bpmnElement="${key}">
      <bpmndi:BPMNShape id="StartEvent_1_di" bpmnElement="StartEvent_1">
        <dc:Bounds x="180" y="160" width="36" height="36" />
      </bpmndi:BPMNShape>
    </bpmndi:BPMNPlane>
  </bpmndi:BPMNDiagram>
</bpmn:definitions>`
}

function init() {
  nextTick(async () => {
    if (!modeler) {
      modeler = new BpmnModeler({
        container: canvasRef.value,
        moddleExtensions: { flowable: flowableModdle }
      })
      modeler.on('selection.changed', (event) => {
        const element = event.newSelection && event.newSelection[0]
        selected.value = element || null
        if (!element) return
        const bo = element.businessObject || {}
        nodeForm.value = {
          name: bo.name || '',
          formKey: bo.formKey || '',
          ...parseStrategy(bo)
        }
      })
    }

    let xml = ''
    if (props.defId) {
      const response = await getProcessXml(props.defId)
      xml = response.data
    } else {
      processKey.value = processKey.value || `process_${Date.now()}`
      xml = templateXml(processKey.value)
    }
    await modeler.importXML(xml)
    modeler.get('canvas').zoom('fit-viewport')

    const definitions = modeler.get('canvas').getRootElement().businessObject
    const process = (definitions.rootElements || []).find((item) => item.$type === 'bpmn:Process')
    if (process) {
      processKey.value = process.id
      processName.value = process.name || ''
    }
  })
}

function destroy() {
  if (modeler) {
    modeler.destroy()
    modeler = null
  }
  selected.value = null
  processName.value = ''
  processKey.value = ''
}

function applyProps() {
  if (!selected.value) return
  const modeling = modeler.get('modeling')
  const payload = { name: nodeForm.value.name }
  if (isUserTask.value) {
    const strategy = nodeForm.value.strategy
    const value = (nodeForm.value.strategyValue || '').trim()
    payload['flowable:assignee'] = undefined
    payload['flowable:candidateGroups'] = undefined
    if (strategy === 'user') {
      payload['flowable:assignee'] = value || undefined
    } else if (strategy === 'initiator') {
      payload['flowable:assignee'] = value ? '${' + value + '}' : undefined
    } else if (strategy === 'expression') {
      payload['flowable:candidateGroups'] = value || undefined
    } else {
      payload['flowable:candidateGroups'] = value ? strategy + ':' + value : undefined
    }
    payload['flowable:formKey'] = nodeForm.value.formKey || undefined
  }
  modeling.updateProperties(selected.value, payload)
  ElMessage.success(t('page.workflow.designer.applied'))
}

async function currentXml() {
  if (!processKey.value) throw new Error('process key required')
  const registry = modeler.get('elementRegistry')
  const processElement = registry.getAll().find((element) => element.type === 'bpmn:Process')
  if (processElement) {
    modeler.get('modeling').updateProperties(processElement, {
      id: processKey.value,
      name: processName.value || processKey.value
    })
  }
  const { xml } = await modeler.saveXML({ format: true })
  return xml
}

async function save() {
  if (!processKey.value.trim()) {
    ElMessage.warning(t('page.workflow.designer.keyRequired'))
    return
  }
  saving.value = true
  try {
    const xml = await currentXml()
    const fileName = `${processKey.value}.bpmn20.xml`
    const formData = new FormData()
    formData.append('file', new File([xml], fileName, { type: 'application/xml' }))
    formData.append('categoryKey', props.categoryKey || 'general')
    formData.append('remark', t('page.workflow.designer.remark'))
    await importProcess(formData)
    ElMessage.success(t('page.workflow.designer.saved'))
    emit('saved')
    emit('update:modelValue', false)
  } catch (error) {
    ElMessage.error(error?.message || t('page.workflow.designer.saveFailed'))
  } finally {
    saving.value = false
  }
}

async function download() {
  try {
    const xml = await currentXml()
    const blob = new Blob([xml], { type: 'application/xml' })
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = `${processKey.value || 'process'}.bpmn20.xml`
    link.click()
    URL.revokeObjectURL(url)
  } catch (error) {
    ElMessage.error(error?.message || t('page.workflow.designer.saveFailed'))
  }
}
</script>

<style scoped>
.wf-designer {
  display: flex;
  flex-direction: column;
  height: calc(100vh - 120px);
}

.wf-designer__bar {
  display: flex;
  gap: 8px;
  align-items: center;
  padding-bottom: 10px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.bar-item {
  width: 240px;
}

.bar-spacer {
  flex: 1;
}

.wf-designer__body {
  display: flex;
  flex: 1;
  min-height: 0;
  padding-top: 10px;
}

.wf-designer__canvas {
  flex: 1;
  min-width: 0;
  height: 100%;
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 4px;
  background: #fff;
}

.wf-designer__panel {
  width: 260px;
  margin-left: 12px;
  padding: 12px;
  overflow-y: auto;
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 4px;
}

.wf-designer__panel h4 {
  margin: 0 0 10px;
  font-size: 13px;
  color: var(--el-text-color-secondary);
}
</style>