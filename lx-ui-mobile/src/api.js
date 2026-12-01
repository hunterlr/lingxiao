/**
 * 接口层：只依赖 fetch，不绑框架。
 *
 * 登录态放 localStorage（key 与后台一致：lx-platform-token），
 * 请求头携带，方便以后迁到 uni-app / 小程序。
 */
const TOKEN_KEY = 'lx-platform-token'
const USER_KEY = 'lx-mobile-user'

const BASE = import.meta.env.VITE_API_BASE || ''

export function getToken() {
  return localStorage.getItem(TOKEN_KEY) || ''
}

export function getUser() {
  try {
    return JSON.parse(localStorage.getItem(USER_KEY) || 'null')
  } catch (e) {
    return null
  }
}

export function saveSession(token, user) {
  localStorage.setItem(TOKEN_KEY, token)
  if (user) {
    localStorage.setItem(USER_KEY, JSON.stringify(user))
  }
}

export function clearSession() {
  localStorage.removeItem(TOKEN_KEY)
  localStorage.removeItem(USER_KEY)
}

async function request(path, { method = 'GET', body, params } = {}) {
  let url = BASE + path
  if (params) {
    const query = new URLSearchParams()
    Object.entries(params).forEach(([key, value]) => {
      if (value !== undefined && value !== null && value !== '') {
        query.append(key, value)
      }
    })
    const text = query.toString()
    if (text) {
      url += (url.includes('?') ? '&' : '?') + text
    }
  }
  const headers = { Accept: 'application/json' }
  if (body) headers['Content-Type'] = 'application/json'
  const token = getToken()
  if (token) headers['lx-platform-token'] = token

  const res = await fetch(url, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined
  })
  const text = await res.text()
  let json = null
  try {
    json = JSON.parse(text)
  } catch (e) {
    json = { code: res.status, msg: text || '服务返回异常' }
  }
  if (json && json.code !== 0) {
    // 1002 = 未登录 / 过期，统一回登录页
    if (json.code === 1002) {
      clearSession()
      if (!location.hash.startsWith('#/login')) {
        location.hash = '#/login'
      }
    }
    const error = new Error(json.msg || '请求失败')
    error.code = json.code
    throw error
  }
  return json ? json.data : null
}

/* ==================== 认证 ==================== */

export async function login(username, password) {
  const data = await request('/api/admin/auth/login', {
    method: 'POST',
    body: { username, password }
  })
  saveSession(data.tokenValue)
  const info = await request('/api/admin/auth/info')
  const user = { userId: info.userId, username: info.username, nickname: info.nickname }
  saveSession(data.tokenValue, user)
  return user
}

/* ==================== 待办 ==================== */

export function listTodo(params) {
  return request('/api/admin/workflow/task/todo', { params })
}

export function claimTask(taskId) {
  return request(`/api/admin/workflow/task/${taskId}/claim`, { method: 'POST' })
}

export function completeTask(taskId, comment) {
  return request(`/api/admin/workflow/task/${taskId}/complete`, { method: 'POST', body: { comment } })
}

export function rejectTask(taskId, comment) {
  return request(`/api/admin/workflow/task/${taskId}/reject`, { method: 'POST', body: { comment } })
}

export function returnTask(taskId, comment) {
  return request(`/api/admin/workflow/task/${taskId}/return`, { method: 'POST', body: { comment } })
}

/* ==================== 详情 ==================== */

export function getInstance(processInstanceId) {
  return request(`/api/admin/workflow/instance/${processInstanceId}`)
}

export function getInstanceForm(processInstanceId) {
  return request(`/api/admin/workflow/instance/${processInstanceId}/form`)
}

/* ==================== 发起 / 我发起的 ==================== */

export function listStartable() {
  return request('/api/admin/workflow/instance/startable')
}

export function getStartForm(processKey) {
  return request('/api/admin/workflow/instance/form', { params: { processKey } })
}

export function startProcess(payload) {
  return request('/api/admin/workflow/instance/start', { method: 'POST', body: payload })
}

export function listMine(params) {
  return request('/api/admin/workflow/instance/mine', { params })
}

export function withdrawInstance(processInstanceId) {
  return request(`/api/admin/workflow/instance/${processInstanceId}/withdraw`, { method: 'PUT' })
}

/* ==================== 已办 ==================== */

export function listDone(params) {
  return request('/api/admin/workflow/task/done', { params })
}

/* ==================== 审批人搜索 ==================== */

export function searchWorkflowUsers(keyword) {
  return request('/api/admin/workflow/identity/users', { params: { keyword, limit: 20 } })
}