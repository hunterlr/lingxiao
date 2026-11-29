<template>
  <div class="page">
    <div class="login-wrap">
      <div class="brand">
        <div class="brand-name">凌霄审批</div>
        <div class="brand-sub">用后台账号登录，只处理待办</div>
      </div>

      <div class="card">
        <div class="field" style="border-bottom: none; display: block">
          <div class="field-label" style="margin-bottom: 6px">账号</div>
          <input v-model="username" class="input" autocomplete="username" placeholder="用户名" />
        </div>
        <div class="field" style="border-bottom: none; display: block; margin-top: 12px">
          <div class="field-label" style="margin-bottom: 6px">密码</div>
          <input
            v-model="password"
            class="input"
            type="password"
            autocomplete="current-password"
            placeholder="登录密码"
            @keyup.enter="submit"
          />
        </div>
      </div>

      <button class="btn" :disabled="loading" @click="submit">
        {{ loading ? '登录中…' : '登录' }}
      </button>
      <div class="muted" style="text-align: center; margin-top: 14px">{{ error }}</div>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { login } from '../api'

/**
 * 登录页：后台账号，登录态存 localStorage，与后台共用 lx-platform-token。
 */
const router = useRouter()
const username = ref('')
const password = ref('')
const loading = ref(false)
const error = ref('')

async function submit() {
  if (!username.value || !password.value) {
    error.value = '请输入账号和密码'
    return
  }
  loading.value = true
  error.value = ''
  try {
    await login(username.value.trim(), password.value)
    router.replace('/todo')
  } catch (e) {
    error.value = e.message || '登录失败'
  } finally {
    loading.value = false
  }
}
</script>