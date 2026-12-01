<template>
  <nav class="tabbar">
    <a
      v-for="item in items"
      :key="item.key"
      class="tab-item"
      :class="{ active: item.key === active }"
      @click="go(item)"
    >
      {{ item.label }}
    </a>
  </nav>
</template>

<script setup>
import { useRouter } from 'vue-router'

/**
 * 底部导航：待办 / 发起 / 我发起 / 已办。
 * 用 replace 而不是 push，避免来回点把历史堆满，返回键行为更可预期。
 */
const props = defineProps({
  active: { type: String, default: 'todo' }
})

const router = useRouter()
const items = [
  { key: 'todo', label: '待办', path: '/todo' },
  { key: 'start', label: '发起', path: '/start' },
  { key: 'mine', label: '我发起', path: '/mine' },
  { key: 'done', label: '已办', path: '/done' }
]

function go(item) {
  if (item.key !== props.active) {
    router.replace(item.path)
  }
}
</script>