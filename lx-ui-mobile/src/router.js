import { createRouter, createWebHashHistory } from 'vue-router'
import { getToken } from './api'
import Login from './pages/Login.vue'
import Todo from './pages/Todo.vue'
import Detail from './pages/Detail.vue'

/**
 * hash 路由：静态托管到任意子目录都不需要服务端 rewrite。
 */
const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: '/', redirect: '/todo' },
    { path: '/login', component: Login },
    { path: '/todo', component: Todo },
    { path: '/detail/:processInstanceId', component: Detail }
  ]
})

router.beforeEach((to) => {
  if (to.path !== '/login' && !getToken()) {
    return '/login'
  }
  if (to.path === '/login' && getToken()) {
    return '/todo'
  }
  return true
})

export default router