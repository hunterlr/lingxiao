import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

/**
 * 移动端 H5：只做登录 / 待办 / 详情与审批三页。
 *
 * <p>接口全部复用 /api/admin/workflow/**，登录态用 lx-platform-token 请求头，
 * 不吃 Cookie——以后换成 uni-app 或小程序，这套请求层可以直接带走。</p>
 *
 * <p>base 用相对路径 + hash 路由：静态托管到任意子目录都不需要 rewrite 规则。</p>
 */
export default defineConfig({
  base: './',
  plugins: [vue()],
  server: {
    port: 3200,
    proxy: {
      '/api': {
        target: process.env.VITE_PROXY_TARGET || 'http://127.0.0.1:8080',
        changeOrigin: true
      }
    }
  }
})