import { createRouter, createWebHashHistory } from 'vue-router'
import { getToken } from './api'
import Login from './pages/Login.vue'
import Todo from './pages/Todo.vue'
import Detail from './pages/Detail.vue'
import Start from './pages/Start.vue'
import Mine from './pages/Mine.vue'
import Done from './pages/Done.vue'

/**
 * hash 路由：静态托管到任意子目录都不需要服务端 rewrite。
 */
const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: '/', redirect: '/todo' },
    { path: '/login', component: Login },
    { path: '/todo', component: Todo },
    { path: '/start', component: Start },
    { path: '/mine', component: Mine },
    { path: '/done', component: Done },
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