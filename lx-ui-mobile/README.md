# lx-ui-mobile

移动端 H5：**登录 / 待办 / 详情与审批** 三个页面，接口全部复用 `/api/admin/workflow/**`。

## 技术栈与范围

| 项 | 说明 |
|---|---|
| 栈 | Vue3 + Vite + vue-router（hash 路由），无 UI 框架，样式手写 |
| 做 | 登录（后台账号）、我的待办（认领）、详情（表单只读 / 意见汇总 / 流程进度）、同意 / 退回 / 驳回 |
| 不做 | 发起流程、已办列表、附件、消息推送、微信小程序发布 |

## 与 `docs/08` §15.5 的差异

原计划 uni-app；当前环境的 `npm` 是 WSL 存根，装不了 uni-app 的 CLI 依赖，
先用同版本 Vue3 + Vite 把三页跑通。**接口层与登录态（`lx-platform-token` 请求头、
localStorage 存取）已按跨端写好**，后续迁 uni-app 只换视图层与构建配置。

## 开发与构建

```bash
npm install
npm run dev      # http://localhost:3200，/api 代理到 127.0.0.1:8080
npm run build    # 产物在 dist/
```

- 生产托管：`dist` 放任意静态目录，`base` 是相对路径、路由用 hash，不需要 rewrite。
- `/api` 由 Nginx 反代到后端，同域即可，不吃 Cookie。

## 页面

| 路由 | 页面 | 说明 |
|---|---|---|
| `#/login` | 登录 | 账号密码；登录后拉 `/auth/info` 存昵称 |
| `#/todo` | 待办 | 候选任务显示「待认领」；点卡片进详情 |
| `#/detail/:pi?taskId=&claimed=` | 详情 | 表单只读、意见汇总（x/y）、时间线；底部「办理」打开意见面板 |

## 登录态

- 与后台共用 `lx-platform-token`，请求头携带；返回 1002 自动清会话并跳登录。
- 单会话策略沿用后端配置：重新登录会踢掉旧 Token。