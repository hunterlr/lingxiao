<template>
  <div class="page with-tabbar">
    <div class="navbar">
      发起流程
      <span class="nav-right" @click="logout">退出</span>
    </div>

    <div class="scroll">
      <template v-if="!selected">
        <div class="muted" style="margin-bottom: 10px">选择一个流程开始填写</div>
        <div v-if="loading" class="empty">加载中…</div>
        <div v-else-if="!processes.length" class="empty">没有可发起的流程</div>
        <div v-for="item in processes" :key="item.processKey" class="card" @click="selectProcess(item)">
          <div class="row-between">
            <div class="card-title">{{ item.name }}</div>
            <span class="tag tag-info">{{ item.categoryName || '通用' }}</span>
          </div>
          <div class="muted" style="margin-top: 4px">
            {{ item.processKey }}
            <template v-if="item.formName"> · 表单：{{ item.formName }}</template>
          </div>
          <div v-if="item.remark" class="muted" style="margin-top: 4px">{{ item.remark }}</div>
        </div>
      </template>

      <template v-else>
        <div class="card">
          <div class="row-between">
            <div class="card-title">{{ selected.name }}</div>
            <span class="nav-link" @click="backToList">重选</span>
          </div>
          <div class="muted">{{ selected.processKey }}</div>
        </div>

        <div class="form-block">
          <div class="form-label">标题<span class="req">*</span></div>
          <input v-model="title" class="input" maxlength="200" placeholder="一句话说明要办什么" />
        </div>

        <div class="form-block">
          <div class="form-label">说明</div>
          <textarea v-model="remark" class="textarea" maxlength="500" placeholder="可选，补充背景信息"></textarea>
        </div>

        <div v-if="schemaLoading" class="empty">表单加载中…</div>
        <div v-else-if="!fields.length" class="muted" style="margin: 8px 0 16px">
          该流程没有绑定表单，填好标题即可发起。
        </div>

        <div v-for="field in fields" :key="field.key" class="form-block">
          <div class="form-label">
            {{ field.label }}<span v-if="field.required" class="req">*</span>
          </div>

          <input
            v-if="field.type === 'input'"
            v-model="formData[field.key]"
            class="input"
            :maxlength="field.maxLength || 200"
            :placeholder="field.placeholder || ''"
          />

          <textarea
            v-else-if="field.type === 'textarea'"
            v-model="formData[field.key]"
            class="textarea"
            :maxlength="field.maxLength || 500"
            :placeholder="field.placeholder || ''"
          ></textarea>

          <input
            v-else-if="field.type === 'number'"
            v-model="formData[field.key]"
            class="input"
            type="number"
            :step="field.precision ? 1 / Math.pow(10, field.precision) : 'any'"
            :min="field.min !== null && field.min !== undefined ? field.min : undefined"
            :max="field.max !== null && field.max !== undefined ? field.max : undefined"
          />

          <select v-else-if="field.type === 'select'" v-model="formData[field.key]" class="input">
            <option value="">请选择</option>
            <option v-for="option in field.options || []" :key="option.value" :value="option.value">
              {{ option.label }}
            </option>
          </select>

          <div v-else-if="field.type === 'radio'" class="radio-row">
            <label v-for="option in field.options || []" :key="option.value" class="radio-item">
              <input v-model="formData[field.key]" type="radio" :value="option.value" />
              {{ option.label }}
            </label>
          </div>

          <input v-else-if="field.type === 'date'" v-model="formData[field.key]" class="input" type="date" />

          <input
            v-else-if="field.type === 'datetime'"
            v-model="formData[field.key]"
            class="input"
            type="datetime-local"
          />

          <label v-else-if="field.type === 'switch'" class="switch-row">
            <input v-model="formData[field.key]" type="checkbox" />
            <span>{{ formData[field.key] ? '是' : '否' }}</span>
          </label>

          <div v-else-if="field.type === 'user'" class="user-block">
            <input
              v-model="userKeywords[field.key]"
              class="input"
              :placeholder="field.multiple ? '搜索账号或昵称，可多选' : '搜索账号或昵称'"
              @input="onSearch(field)"
            />
            <div v-if="(userResults[field.key] || []).length" class="user-options">
              <div
                v-for="user in userResults[field.key]"
                :key="user.userId"
                class="user-option"
                @click="pickUser(field, user)"
              >
                <span>{{ user.nickname || user.username }}</span>
                <span class="muted">
                  {{ user.username }}<template v-if="user.deptName"> · {{ user.deptName }}</template>
                </span>
              </div>
            </div>
            <div v-if="(picked[field.key] || []).length" class="chips">
              <span v-for="user in picked[field.key]" :key="user.userId" class="chip">
                {{ user.nickname || user.username }}
                <i class="chip-x" @click="removeUser(field, user)">×</i>
              </span>
            </div>
            <div v-if="field.multiple" class="muted" style="margin-top: 6px">可多选，顺序不影响结果</div>
          </div>
        </div>

        <button class="btn" style="margin: 18px 0 8px" :disabled="submitting || schemaLoading" @click="submit">
          {{ submitting ? '提交中…' : '提交发起' }}
        </button>
        <div style="height: 8px"></div>
      </template>
    </div>

    <MobileTabbar active="start" />
    <div v-if="toast" class="toast">{{ toast }}</div>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import MobileTabbar from '../components/MobileTabbar.vue'
import {
  clearSession,
  getStartForm,
  listStartable,
  searchWorkflowUsers,
  startProcess
} from '../api'

/**
 * 发起流程：先选流程，再按绑定表单渲染字段。
 *
 * <p>字段 key 就是流程变量名；user 字段用轻量搜索选人，提交时同时带
 * assigneeNames，详情页才能显示姓名而不是 ID。</p>
 */
const router = useRouter()

const loading = ref(true)
const schemaLoading = ref(false)
const submitting = ref(false)
const processes = ref([])
const selected = ref(null)
const fields = ref([])
const title = ref('')
const remark = ref('')
const toast = ref('')

const formData = reactive({})
const userKeywords = reactive({})
const userResults = reactive({})
const picked = reactive({})
const assigneeNames = reactive({})
const timers = {}

function showToast(text) {
  toast.value = text
  setTimeout(() => (toast.value = ''), 2000)
}

function resetForm() {
  Object.keys(formData).forEach((key) => delete formData[key])
  Object.keys(userKeywords).forEach((key) => delete userKeywords[key])
  Object.keys(userResults).forEach((key) => delete userResults[key])
  Object.keys(picked).forEach((key) => delete picked[key])
  Object.keys(assigneeNames).forEach((key) => delete assigneeNames[key])
  title.value = ''
  remark.value = ''
  fields.value = []
}

async function loadProcesses() {
  loading.value = true
  try {
    processes.value = (await listStartable()) || []
  } catch (e) {
    showToast(e.message || '加载失败')
  } finally {
    loading.value = false
  }
}

async function selectProcess(item) {
  selected.value = item
  resetForm()
  schemaLoading.value = true
  try {
    const form = await getStartForm(item.processKey)
    fields.value = form?.schema?.fields || []
    fields.value.forEach((field) => initField(field))
  } catch (e) {
    showToast(e.message || '表单加载失败')
    fields.value = []
  } finally {
    schemaLoading.value = false
  }
}

function initField(field) {
  if (field.type === 'user') {
    formData[field.key] = field.multiple ? [] : ''
    picked[field.key] = []
    userResults[field.key] = []
    userKeywords[field.key] = ''
    return
  }
  if (field.type === 'switch') {
    formData[field.key] = field.defaultValue === 'true'
    return
  }
  formData[field.key] = field.defaultValue === undefined || field.defaultValue === null ? '' : field.defaultValue
}

function backToList() {
  selected.value = null
  resetForm()
}

function onSearch(field) {
  const keyword = (userKeywords[field.key] || '').trim()
  clearTimeout(timers[field.key])
  if (!keyword) {
    userResults[field.key] = []
    return
  }
  timers[field.key] = setTimeout(async () => {
    try {
      userResults[field.key] = (await searchWorkflowUsers(keyword)) || []
    } catch (e) {
      userResults[field.key] = []
    }
  }, 250)
}

function pickUser(field, user) {
  assigneeNames[user.userId] = user.nickname || user.username
  if (field.multiple) {
    const list = formData[field.key] || []
    if (!list.includes(user.userId)) {
      list.push(user.userId)
      formData[field.key] = list
      picked[field.key] = [...(picked[field.key] || []), user]
    }
    userKeywords[field.key] = ''
    userResults[field.key] = []
    return
  }
  formData[field.key] = user.userId
  picked[field.key] = [user]
  userKeywords[field.key] = ''
  userResults[field.key] = []
}

function removeUser(field, user) {
  if (field.multiple) {
    formData[field.key] = (formData[field.key] || []).filter((id) => id !== user.userId)
    picked[field.key] = (picked[field.key] || []).filter((item) => item.userId !== user.userId)
    return
  }
  formData[field.key] = ''
  picked[field.key] = []
}

function validate() {
  if (!title.value.trim()) {
    showToast('请填写标题')
    return false
  }
  for (const field of fields.value) {
    if (!field.required) continue
    const value = formData[field.key]
    const empty =
      value === undefined ||
      value === null ||
      value === '' ||
      (Array.isArray(value) && !value.length) ||
      (field.type === 'switch' && value !== true)
    if (empty) {
      showToast(`请填写「${field.label}」`)
      return false
    }
  }
  return true
}

function normalizedFormData() {
  const data = {}
  fields.value.forEach((field) => {
    const value = formData[field.key]
    if (field.type === 'number') {
      data[field.key] = value === '' || value === null || value === undefined ? null : Number(value)
    } else if (field.type === 'switch') {
      data[field.key] = value === true
    } else {
      data[field.key] = value
    }
  })
  return data
}

async function submit() {
  if (!validate()) return
  submitting.value = true
  try {
    await startProcess({
      processKey: selected.value.processKey,
      title: title.value.trim(),
      remark: remark.value.trim(),
      formData: normalizedFormData(),
      assigneeNames: { ...assigneeNames }
    })
    showToast('已提交')
    setTimeout(() => router.replace('/mine'), 600)
  } catch (e) {
    showToast(e.message || '发起失败')
  } finally {
    submitting.value = false
  }
}

function logout() {
  clearSession()
  router.replace('/login')
}

onMounted(loadProcesses)
</script>