<template>
  <header class="navbar">
    <div class="navbar-left">
      <el-icon class="hamburger" @click="appStore.toggleSidebar()">
        <Expand v-if="appStore.sidebarCollapsed" />
        <Fold v-else />
      </el-icon>
      <Breadcrumb />
    </div>

    <div class="navbar-right">
      <el-popover
        v-if="messageEnabled"
        placement="bottom-end"
        :width="360"
        trigger="click"
        @show="loadMessages"
      >
        <template #reference>
          <span class="navbar-icon bell-wrap">
            <el-badge :value="unread" :hidden="unread === 0" :max="99">
              <el-icon><Bell /></el-icon>
            </el-badge>
          </span>
        </template>
        <div class="msg-panel">
          <div class="msg-head">
            <span>{{ t('page.workflow.message.title') }}</span>
            <el-button link type="primary" size="small" :disabled="unread === 0" @click="markAll">
              {{ t('page.workflow.message.readAll') }}
            </el-button>
          </div>
          <div v-if="!messages.length" class="msg-empty">{{ t('page.workflow.message.empty') }}</div>
          <div v-for="item in messages" :key="item.msgId" class="msg-item" @click="openMessage(item)">
            <div class="msg-item-head">
              <span :class="item.readFlag === '0' ? 'msg-dot' : 'msg-dot read'"></span>
              <span class="msg-title">{{ item.title }}</span>
            </div>
            <div class="msg-content">{{ item.content }}</div>
            <div class="msg-time">{{ (item.createTime || '').replace('T', ' ').slice(0, 16) }}</div>
          </div>
        </div>
      </el-popover>

      <el-dropdown trigger="click" @command="handleLocale">
        <span class="lang-chip" :title="t('layout.language')">{{ localeStore.shortLabel }}</span>
        <template #dropdown>
          <el-dropdown-menu>
            <el-dropdown-item
              v-for="item in SUPPORTED_LOCALES"
              :key="item.value"
              :command="item.value"
              :disabled="item.value === localeStore.locale"
            >
              {{ item.label }}
            </el-dropdown-item>
          </el-dropdown-menu>
        </template>
      </el-dropdown>

      <el-tooltip :content="t('layout.fullscreen')" placement="bottom">
        <el-icon class="navbar-icon" @click="toggleFullscreen">
          <FullScreen />
        </el-icon>
      </el-tooltip>

      <el-tooltip :content="appStore.isDark ? t('layout.lightMode') : t('layout.darkMode')" placement="bottom">
        <el-icon class="navbar-icon" @click="appStore.toggleDark()">
          <Sunny v-if="appStore.isDark" />
          <Moon v-else />
        </el-icon>
      </el-tooltip>

      <el-tooltip :content="t('layout.themeSetting')" placement="bottom">
        <el-icon class="navbar-icon" @click="appStore.openThemeDrawer()">
          <Setting />
        </el-icon>
      </el-tooltip>

      <el-dropdown trigger="click" @command="handleCommand">
        <div class="user-chip">
          <el-avatar :size="30" :src="avatarUrl" class="user-avatar">
            {{ initials }}
          </el-avatar>
          <div class="user-meta">
            <span class="user-name">{{ auth.displayName }}</span>
            <span class="user-role">{{ auth.roleLabel }}</span>
          </div>
          <el-icon class="user-arrow"><ArrowDown /></el-icon>
        </div>
        <template #dropdown>
          <el-dropdown-menu>
            <el-dropdown-item command="profile">
              <el-icon><User /></el-icon>
              {{ t('layout.profile') }}
            </el-dropdown-item>
            <el-dropdown-item command="logout" divided>
              <el-icon><SwitchButton /></el-icon>
              {{ t('layout.logout') }}
            </el-dropdown-item>
          </el-dropdown-menu>
        </template>
      </el-dropdown>
    </div>
  </header>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  ArrowDown,
  Bell,
  Expand,
  Fold,
  FullScreen,
  Moon,
  Setting,
  Sunny,
  SwitchButton,
  User
} from '@element-plus/icons-vue'
import Breadcrumb from './Breadcrumb.vue'
import { SUPPORTED_LOCALES } from '@/i18n'
import { useAppStore } from '@/store/app'
import { useAuthStore } from '@/store/auth'
import { useLocaleStore } from '@/store/locale'
import { resetDynamicRoutes } from '@/router/dynamic'
import { resolveAssetUrl } from '@/utils/asset'
import { listMessages, readAllMessages, readMessage, unreadMessageCount } from '@/api/workflow'

/**
 * 顶栏：折叠开关、面包屑、语言切换、全屏、用户菜单。
 *
 * <p>退出登录必须同时做三件事：调后端销毁 Token、清 Pinia、移除动态路由。
 * 少做最后一步的话，换账号登录后旧账号的菜单路由仍然存在，
 * 会出现“菜单看不到但 URL 能进页面”的假象。</p>
 */
const router = useRouter()
const { t } = useI18n()
const appStore = useAppStore()
const auth = useAuthStore()
const localeStore = useLocaleStore()

const initials = computed(() => {
  const name = auth.displayName || 'LX'
  return name.slice(0, 1).toUpperCase()
})

/** 头像地址：兼容外链、站内绝对路径和文件 ID。 */
const avatarUrl = computed(() => resolveAssetUrl(auth.avatar))

/* ==================== 站内信 ==================== */
const unread = ref(0)
const messages = ref([])
// 工作流模块关闭时接口 404，这里静默隐藏铃铛
const messageEnabled = ref(true)
let pollTimer = null

async function refreshUnread() {
  try {
    unread.value = (await unreadMessageCount()) || 0
  } catch (e) {
    messageEnabled.value = false
  }
}

async function loadMessages() {
  try {
    const data = await listMessages({ pageNum: 1, pageSize: 10 })
    messages.value = data?.records || []
    unread.value = data?.total ? unread.value : unread.value
  } catch (e) {
    messages.value = []
  }
}

async function openMessage(item) {
  if (item.readFlag === '0') {
    await readMessage(item.msgId).catch(() => null)
    unread.value = Math.max(0, unread.value - 1)
    item.readFlag = '1'
  }
  // 待办类消息去待办，结果/退回类去我发起的
  router.push(item.msgType === 'task' || item.msgType === 'urge' ? '/workflow/todo' : '/workflow/mine')
}

async function markAll() {
  await readAllMessages()
  unread.value = 0
  messages.value = messages.value.map((item) => ({ ...item, readFlag: '1' }))
}

onMounted(() => {
  refreshUnread()
  pollTimer = setInterval(refreshUnread, 60000)
})

onUnmounted(() => {
  if (pollTimer) clearInterval(pollTimer)
})

function toggleFullscreen() {
  if (document.fullscreenElement) {
    document.exitFullscreen()
  } else {
    document.documentElement.requestFullscreen()
  }
}

function handleLocale(locale) {
  localeStore.setLocale(locale)
}

async function handleCommand(command) {
  if (command === 'profile') {
    router.push('/profile')
    return
  }
  if (command === 'logout') {
    try {
      await ElMessageBox.confirm(t('layout.logoutConfirm'), t('layout.logoutTitle'), {
        type: 'warning',
        confirmButtonText: t('layout.logout'),
        cancelButtonText: t('common.cancel')
      })
    } catch (e) {
      return
    }
    await auth.logout()
    resetDynamicRoutes()
    ElMessage.success(t('layout.logoutDone'))
    router.replace('/login')
  }
}
</script>

<style scoped>
.navbar {
  height: var(--lx-header-height);
  flex-shrink: 0;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 16px;
  background: var(--lx-card-bg);
  border-bottom: 1px solid var(--lx-border);
  position: sticky;
  top: 0;
  z-index: 900;
  transition: background-color 0.2s ease, border-color 0.2s ease;
}

.navbar-left,
.navbar-right {
  display: flex;
  align-items: center;
  gap: 14px;
}

.hamburger,
.navbar-icon {
  /* Element Plus 的 .el-icon 固定 width/height: 1em，只调 font-size 不会扩大点击区域，
     这里显式给 38x38，图标 22px，兼顾可见性与可点性 */
  width: 38px;
  height: 38px;
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-size: 22px;
  color: var(--lx-text);
  cursor: pointer;
  padding: 0;
  border-radius: 8px;
  line-height: 1;
  transition: background 0.15s, color 0.15s;
}

.hamburger:hover,
.navbar-icon:hover {
  color: var(--lx-primary);
  background: var(--lx-hover-bg);
}

/* 语言切换：用文字胶囊而不是图标，中英文都一眼能认出来 */
.lang-chip {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 34px;
  height: 26px;
  padding: 0 8px;
  border: 1px solid var(--lx-border);
  border-radius: 13px;
  font-size: 12px;
  font-weight: 600;
  color: var(--lx-text);
  cursor: pointer;
  user-select: none;
  transition: color 0.15s, border-color 0.15s, background 0.15s;
}

.lang-chip:hover {
  color: var(--lx-primary);
  border-color: var(--lx-primary);
  background: var(--lx-hover-bg);
}

.user-chip {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 4px 8px;
  border-radius: 8px;
  cursor: pointer;
  transition: background 0.15s;
}

.user-chip:hover {
  background: var(--lx-hover-bg);
}

.user-avatar {
  background: var(--lx-primary);
  color: #fff;
  font-size: 14px;
}

.user-meta {
  display: flex;
  flex-direction: column;
  line-height: 1.2;
}

.user-name {
  font-size: 13px;
  font-weight: 600;
  color: var(--lx-text);
}

.user-role {
  font-size: 11px;
  color: var(--lx-text-secondary);
}

.user-arrow {
  font-size: 12px;
  color: var(--lx-text-secondary);
}

@media (max-width: 768px) {
  .user-meta {
    display: none;
  }
}
.bell-wrap {
  display: inline-flex;
  align-items: center;
  margin-right: 8px;
}

.msg-panel {
  max-height: 420px;
  overflow-y: auto;
}

.msg-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-weight: 600;
  padding-bottom: 8px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.msg-empty {
  padding: 28px 0;
  text-align: center;
  color: var(--el-text-color-secondary);
  font-size: 13px;
}

.msg-item {
  padding: 10px 0;
  border-bottom: 1px solid var(--el-border-color-lighter);
  cursor: pointer;
}

.msg-item:last-child {
  border-bottom: none;
}

.msg-item-head {
  display: flex;
  align-items: center;
  gap: 6px;
}

.msg-dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--el-color-danger);
  flex-shrink: 0;
}

.msg-dot.read {
  background: var(--el-border-color);
}

.msg-title {
  font-size: 13px;
  font-weight: 500;
}

.msg-content {
  font-size: 12px;
  color: var(--el-text-color-regular);
  margin: 4px 0 0 12px;
}

.msg-time {
  font-size: 11px;
  color: var(--el-text-color-secondary);
  margin: 4px 0 0 12px;
}
</style>
