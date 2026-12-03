import http from './request'

/**
 * 工作流接口，对应 /api/admin/workflow/**。
 *
 * <p>模块关闭时后端整组 Controller 不装配，这些请求会得到 404；
 * 前端菜单也不会下发，正常不会触发。</p>
 */

/* ==================== 流程定义 ==================== */

export function listProcessDefs(params) {
  return http.get('/admin/workflow/process/list', { params })
}

export function listProcessCategories() {
  return http.get('/admin/workflow/process/categories')
}

export function importProcess(formData) {
  return http.post('/admin/workflow/process/import', formData, {
    headers: { 'Content-Type': 'multipart/form-data' }
  })
}

/** 读取部署里的 BPMN 原文，供设计器回显 */
export function getProcessXml(defId) {
  return http.get(`/admin/workflow/process/${defId}/xml`)
}

/** 简易审批流：提交节点树，后端转 BPMN 并部署 */
export function saveSimpleProcess(data) {
  return http.post('/admin/workflow/process/simple', data)
}

/** 简易审批流回显；专业模式创建的流程会返回 400 */
export function getSimpleProcess(defId) {
  return http.get(`/admin/workflow/process/${defId}/simple-model`)
}

export function changeProcessStatus(defId, status) {
  return http.put(`/admin/workflow/process/${defId}/status`, null, { params: { status } })
}

export function removeProcess(defId) {
  return http.delete(`/admin/workflow/process/${defId}`)
}

/* ==================== 实例 ==================== */

export function startInstance(data) {
  return http.post('/admin/workflow/instance/start', data)
}

export function listMyInstances(params) {
  return http.get('/admin/workflow/instance/mine', { params })
}

export function getInstance(processInstanceId) {
  return http.get(`/admin/workflow/instance/${processInstanceId}`)
}

export function urgeInstance(processInstanceId) {
  return http.post(`/admin/workflow/instance/${processInstanceId}/urge`)
}

export function withdrawInstance(processInstanceId) {
  return http.put(`/admin/workflow/instance/${processInstanceId}/withdraw`)
}

/** 发起页用：取流程绑定的表单定义（没绑定返回 null） */
export function getProcessForm(processKey) {
  return http.get('/admin/workflow/instance/form', { params: { processKey } })
}

/** 详情页用：实例表单快照 */
export function getInstanceForm(processInstanceId) {
  return http.get(`/admin/workflow/instance/${processInstanceId}/form`)
}

/* ==================== 任务 ==================== */

export function listTodo(params) {
  return http.get('/admin/workflow/task/todo', { params })
}

export function listDone(params) {
  return http.get('/admin/workflow/task/done', { params })
}

export function claimTask(taskId) {
  return http.post(`/admin/workflow/task/${taskId}/claim`)
}

export function completeTask(taskId, data) {
  return http.post(`/admin/workflow/task/${taskId}/complete`, data)
}

export function returnTask(taskId, data) {
  return http.post(`/admin/workflow/task/${taskId}/return`, data)
}

export function rejectTask(taskId, data) {
  return http.post(`/admin/workflow/task/${taskId}/reject`, data)
}

/* ==================== 表单 ==================== */

export function listForms(params) {
  return http.get('/admin/workflow/form/list', { params })
}

export function getForm(formId) {
  return http.get(`/admin/workflow/form/${formId}`)
}

export function addForm(data) {
  return http.post('/admin/workflow/form', data)
}

export function updateForm(formId, data) {
  return http.put(`/admin/workflow/form/${formId}`, data)
}

export function publishForm(formId) {
  return http.post(`/admin/workflow/form/${formId}/publish`)
}

export function removeForm(formId) {
  return http.delete(`/admin/workflow/form/${formId}`)
}

/* ==================== 委托 ==================== */

export function listDelegates() {
  return http.get('/admin/workflow/delegate/list')
}

export function addDelegate(data) {
  return http.post('/admin/workflow/delegate', data)
}

export function updateDelegate(delegateId, data) {
  return http.put(`/admin/workflow/delegate/${delegateId}`, data)
}

export function changeDelegateStatus(delegateId, status) {
  return http.put(`/admin/workflow/delegate/${delegateId}/status`, null, { params: { status } })
}

export function removeDelegate(delegateId) {
  return http.delete(`/admin/workflow/delegate/${delegateId}`)
}
/* ==================== 站内信 ==================== */

export function listMessages(params) {
  return http.get('/admin/workflow/message/list', { params })
}

export function unreadMessageCount() {
  return http.get('/admin/workflow/message/unread-count')
}

export function readMessage(msgId) {
  return http.post(`/admin/workflow/message/${msgId}/read`)
}

export function readAllMessages() {
  return http.post('/admin/workflow/message/read-all')
}
