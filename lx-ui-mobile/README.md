# lx-ui-mobile

移动端 H5：**登录 / 待办 / 发起 / 我发起的 / 已办 / 详情与审批**，接口全部复用 `/api/admin/workflow/**`。

## 技术栈与范围

| 项 | 说明 |
|---|---|
| 栈 | Vue3 + Vite + vue-router（hash 路由），无 UI 框架，样式手写 |
| 做 | 登录（后台账号）、我的待办（认领）、发起流程（按动态表单渲染，含审批人搜索）、我发起的（运行中可撤回）、我的已办、详情（表单只读 / 意见汇总 / 流程进度）、同意 / 退回 / 驳回 |
| 不做 | 附件上传、消息推送、微信小程序发布、真机适配走查 |

## 与 `docs/08` §15.5 的差异

原计划 uni-app；当前环境的 `npm` 是 WSL 存根，装不了 uni-app 的 CLI 依赖，
先用同版本 Vue3 + Vite 把页面跑通。**接口层与登录态（`lx-platform-token` 请求头、
localStorage 存取）已按跨端写好**，后续迁 uni-app 只换视图层与构建配置。

## 开发与构建

```bash
npm install
npm run dev      # http://localhost:3200，/api 代理到 127.0.0.1:8080
npm run build    # 产物在 dist/
```

- 生产托管：`dist` 放任意静态目录，`base` 是相对路径、路由用 hash，不需要 rewrite。
- `/api` 由 Nginx 反代到后端，同域即可，不吃 Cookie。

## 部署

打包与 Nginx 示例在仓库 `deploy/` 里：

```bash
# 构建（CI 与本地一致）
npm ci
npm run build

# 发布包：deploy/package.{sh,ps1} 会把 dist 复制成包内 mobile/
bash deploy/package.sh 1.4.0

# 服务器
sudo cp -R release/lingxiao-1.4.0/mobile/. /opt/lingxiao/mobile/
sudo cp /opt/lingxiao/nginx/lingxiao.conf /etc/nginx/conf.d/lingxiao.conf
sudo nginx -t && sudo systemctl reload nginx
```

- Nginx 用独立的 `m.example.com`：`root /opt/lingxiao/mobile`，`try_files` 兜底，
  `location /api/` 直接反代 `127.0.0.1:8080`；
- 接口基址默认空（同源），需要走别的域名时构建前设 `VITE_API_BASE`；
- 升级只覆盖 `mobile/` 目录，不动后端与门户。

## 页面

| 路由 | 页面 | 说明 |
|---|---|---|
| `#/login` | 登录 | 账号密码；登录后拉 `/auth/info` 存昵称 |
| `#/todo` | 待办 | 候选任务显示「待认领」；点卡片进详情 |
| `#/start` | 发起 | 选流程 → 按绑定表单渲染字段；`user` 字段按账号/昵称搜索选人，提交时带 `assigneeNames` |
| `#/mine` | 我发起的 | 状态标签、当前节点；运行中可撤回 |
| `#/done` | 已办 | 已办任务与意见，点进详情只读 |
| `#/detail/:pi?taskId=&claimed=&from=` | 详情 | 表单只读、意见汇总（x/y）、时间线；`from` 决定返回哪个标签页 |

## 登录态

- 与后台共用 `lx-platform-token`，请求头携带；返回 1002 自动清会话并跳登录。
- 单会话策略沿用后端配置：重新登录会踢掉旧 Token。