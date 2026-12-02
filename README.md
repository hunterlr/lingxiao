<div align="center">

# 凌霄 LingXiao

**一个开箱即用的后台基座：权限、文件、定时任务、代码生成一次到位**

[![CI](https://github.com/hunterlr/lingxiao/actions/workflows/ci.yml/badge.svg)](https://github.com/hunterlr/lingxiao/actions/workflows/ci.yml)
[![JDK](https://img.shields.io/badge/JDK-8%20%7C%2011%20%7C%2017-blue)](docs/11-jdk-engineering.md)
[![Spring Boot](https://img.shields.io/badge/Spring%20Boot-2.7.18-6DB33F)](pom.xml)
[![Vue](https://img.shields.io/badge/Vue-3.5-42B883)](lx-ui-admin/package.json)
[![MySQL](https://img.shields.io/badge/MySQL-5.7%20%7C%208.0-4479A1)](deploy/sql/init-db.sql)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-336791)](docs/14-multi-database.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[中文](README.md) · [English](README.en.md)

</div>

---

凌霄是一套面向中后台系统的**模块化单体**基座。它不是又一个「生成完就扔」的脚手架，而是把后台项目里最费时间的那几件事——登录与权限、文件与图片、定时任务、日志审计、代码生成、部署交付——做成可直接使用的完整闭环，业务代码只管写自己的领域逻辑。

已完成 **v1.0 后台基座、v1.1 CMS、v1.2 会员、v1.3 内容门户、v1.4 多语言与 CMS 模板、v1.5 工作流**（Flowable：动态表单、会签与条件分支、业务审核接入、站内信 / 催办 / 委托），多数据库适配已完成 MySQL 8 与 PostgreSQL 16 的实测。所有业务能力都是可插拔模块，SaaS 多租户后续按同样方式接入，不需要改动基座。

<p align="center">
  <img src="docs/images/02-dashboard.png" width="900" alt="凌霄后台首页" />
</p>

## 功能特性

**权限体系**

- 用户 / 角色 / 菜单 / 部门 / 岗位 / 字典 / 参数 / 公告 八组完整 CRUD
- 菜单驱动动态路由，按钮级权限码（`platform:system:user:add`）
- 五种数据范围：全部、自定义部门、本部门、本部门及以下、仅本人
- 部门树形结构，支持拖拽移动子树

**登录与安全**

- 图形验证码，两级开关（启动参数总闸 + 运行期参数）
- 连续失败 5 次锁定 10 分钟，失败计数落库、不依赖缓存
- 密码复杂度三档：`off` / `basic` / `strong`，新增、重置、自助改密统一校验
- 改密后该账号全部会话立即失效；操作日志密码字段脱敏
- 默认单会话，新登录踢掉旧会话；参数设置可开启多端同时在线
- 删除 / 停用 / 重置密码立即注销该账号的全部会话
- 富文本双向 XSS 清洗（写入与读取各一次，含直接查库断言）

**文件中心**

- 上传 / 秒传 / 搜索 / 改名留痕 / 下载，网格与缩略图视图
- 图片管线：剥离 EXIF、按拍摄方向转正，自动生成 thumb（≤160px）与 medium（≤800px）
- 公开访问 `/api/file/{fileId}?size=thumb|medium`，`StorageService` 抽象，本地磁盘起步

**内容管理（v1.1 模块）**

- 独立模块 `lx-module-cms`，`lx.module.modules.cms.enabled=false` 后接口、迁移、菜单、前端路由一起下线
- 站点 → 栏目树 → 文章 → 标签；栏目闭包表支持多级与子树筛选
- 文章草稿 / 发布 / 下线状态流转，发布与下线独立权限码
- 富文本正文写入与读取双侧白名单清洗，预览与门户看到的内容一致
- 站点 / 栏目 / 标签引用保护；标签不跨站点复用
- Logo / 封面接文件中心图片选择器，选中写 `fileId`，外链继续兼容
- 门户只读接口 `/api/portal/cms/**`：站点、导航树、标签、文章列表 / 详情 / 搜索，只出已发布内容
- 文章回收站、定时发布、内容版本与回滚；回收中的内容不占 slug
- 内容模型与字段设计器（文章 / 图集 / 单页）、单页、导航树、区块、轮播，后台生成一次性票据预览草稿
- 模板编码 + 主题（`list.*` / `detail.*` / `page.*`，三套内置主题），门户按编码映射组件，未知编码回退默认版式

**内容门户（v1.3，`lx-ui-portal`）**

- Nuxt 3 SSR，纯 CSS 无 UI 框架：首页、栏目、文章详情、搜索、标签页、单页、预览页、404
- 页面级 `title / description / canonical / OG`、文章 JSON-LD、`sitemap.xml` / `robots.txt` / `rss.xml`
- 会员注册 / 登录 / 找回密码 / 个人中心 / 收藏 / 点赞 / 评论，Token 存 Cookie，不进 URL
- `/api/**` 由 Nitro 同源代理到后端，浏览器不直连，部署只改环境变量
- 界面中英双语：页头一键切换，文案键可在后台「多语言」里维护并发布
- 英文页内部链接自动带 /en 前缀，切换语言保留当前页面；内容译文按语言发布，未发布回退原文

**会员体系（v1.2 模块）**

- 独立 `lx-module-member`，会员 Token `lx-member-token` 与后台 `lx-platform-token` 完全隔离
- 注册 / 登录 / 找回密码 / 个人中心；验证码、密码策略、失败锁定与限流均可运行期配置
- 收藏 / 点赞写操作幂等；匿名只读统计，登录后附带个人状态
- 评论先审后发：门户提交后待审核，后台通过才公开；评论开关在「会员设置」运行期生效
- 会员总开关或评论开关关闭时接口返回明确业务错误，门户评论区与正文降级不白屏
- 第三方登录覆盖 27 个平台，后台按平台勾选启用并填凭据；总开关关闭时门户隐藏全部按钮
- 第三方登录使用一次性 ticket 换会员 Token，Token 不进 URL；会员与后台账号始终隔离
- 第三方头像自动转存文件中心；同手机号 / 邮箱账号不静默合并，由会员确认绑定或后台合并并留审计
- 站内消息：评论审核结果自动通知作者，门户页头未读角标 + 消息列表；后台可按会员群发系统通知
- 门户头像可直接上传（进文件中心，只存 `fileId`）；「登录设备」可查看 IP / 登录时间并踢掉单台或其它设备
- 登录态换绑手机号 / 邮箱：验证新值归属，已设密码的账号还需当前密码

**多语言（v1.4 模块）**

- 独立模块 `lx-module-i18n`，后端文案从 `messages*.properties` 搬进数据库：数据库已发布值 > 资源包 > 默认文案
- 后台语言管理、翻译工作台（草稿 / CSV 导入导出 / 覆盖率 / 缺失记录）、语言包发布与回滚
- 保存草稿不影响线上，发布才生效；回滚按快照真恢复译文；发布 / 回滚后缓存立即失效，多实例 5 秒内一致
- 门户公开接口 `/api/portal/i18n/**`，带 `ETag`；关闭模块后无 `i18n_*` 表、接口 404、菜单不下发
- CMS 内容按语言人工维护：译文只存草稿 / 已发布，未发布回退默认语言；后台「翻译」入口可复制原文再改写
- 门户语言寻址可配：`path`（`/en/article/1`，默认）/ `query` / `cookie`，默认语言与是否带前缀都能改；path 模式出 hreflang 与多语言 sitemap

**工作流（v1.5 模块）**

- 独立模块 `lx-module-workflow`，引擎 Flowable 6.8（自建配置，模块关闭时引擎不启动、`ACT_*` 不建）
- 流程定义：上传 BPMN 部署、启停、删除；内置两级审批示例，首次启用自动部署
- 可视化设计器（bpmn-js）：画布新建 / 回显编辑、节点属性（办理人变量 / 候选组 / 表单）、下载 XML、保存并部署
- 动态表单：字段列表编辑器（9 种字段）、编辑与发布分离、发布快照；发起按表单渲染，实例定格快照
- 我的待办 / 已办 / 我发起的（含时间线）；同意、驳回（即终止）、撤回（下一节点未办理前）
- 多人审批：会签（按比例通过）、或签（首人通过）；BPMN 排他网关做金额等条件分支
- 业务接入：文章「提交审核」走流程，审核中门户不可见，通过自动上线、驳回回草稿
- 审批人策略：指定用户 / 发起人自选 / 角色 / 部门（含下级）/ 部门负责人 / 岗位 / 流程表达式；有资格的人认领后办理，认领后其他人不再看到
- 退回上一节点：串行流程退回重审（流程继续、变量保留），与「驳回即终止」并存
- 意见汇总：详情按节点分组显示逐人意见与会签进度（x/y，只数同意）
- 移动端 H5：`lx-ui-mobile` 六个页面（登录 / 待办 / 发起 / 我发起的 / 已办 / 详情与审批），接口与后台同一套
- 站内信：任务到达 / 结果 / 退回四类消息，后台铃铛未读数轮询；候选组任务不群发
- 催办：发起人催当前办理人（30 分钟一次），未认领任务拒绝，催办意见进时间线
- 委托代理：请假期间把审批交给同事，代理人待办标记「代 X」，办理后意见留痕
- 业务只依赖 `WorkflowEngine` 接口；审批意见落 `ACT_HI_COMMENT`，业务表只有 `wf_category` / `wf_process_def`

**运维与工具**

- 定时任务：Spring Task + 数据库锁，建任务 / 启停 / 执行一次 / 执行日志，集群不重复执行
- 系统监控：在线用户（可强退）、服务监控（CPU / 内存 / JVM / 磁盘）、缓存监控（Caffeine / Redis）
- 操作日志与登录日志：分页、筛选、详情、清空
- 代码生成：导入表 → 配置字段 → 预览 → 下载 ZIP，生成 7 个文件 + 可执行菜单 SQL
- 接口文档：SpringDoc + Knife4j，内嵌 `/doc.html`，可复制 Token 直接调试

**界面**

- 亮色 / 暗色 / 跟随系统，6 个主题色 + 自由取色，侧栏深浅可切，偏好存 `localStorage`
- Element Plus 全量主题变量覆盖，暗色下表格、表单、弹窗同步
- 富文本双引擎：wangEditor Next / UEditor Plus，由平台参数切换

**工程**

- Maven 多模块 + 自动装配 + 三层模块开关，**关闭 = 不加载**（Bean、接口、迁移、前端路由一起下线）
- 394 项单元测试（67 个测试类，不依赖 MySQL / Redis），GitHub Actions 覆盖 JDK 8 / 11 / 17、后台前端与门户构建
- 一个 jar 同时跑在 JDK 8 / 11 / 17 上
- 生产配置与发布包组装脚本齐备：`java -jar` + Nginx，prod 关闭生成器 / 接口文档 / SQL 日志

## 界面预览

| 登录 | 首页 |
|:---:|:---:|
| <img src="docs/images/01-login.png" width="430" alt="登录" /> | <img src="docs/images/02-dashboard.png" width="430" alt="首页" /> |
| **用户管理** | **角色授权** |
| <img src="docs/images/03-user.png" width="430" alt="用户管理" /> | <img src="docs/images/04-role.png" width="430" alt="角色授权" /> |
| **参数设置（控件化）** | **字典管理** |
| <img src="docs/images/05-config.png" width="430" alt="参数设置" /> | <img src="docs/images/06-dict.png" width="430" alt="字典管理" /> |

<details>
<summary>展开更多截图（代码生成 / 服务监控 / 定时任务 / 文件中心 / 暗色主题）</summary>

| 代码生成 | 服务监控 |
|:---:|:---:|
| <img src="docs/images/07-gen.png" width="430" alt="代码生成" /> | <img src="docs/images/08-server.png" width="430" alt="服务监控" /> |
| **定时任务** | **文件中心** |
| <img src="docs/images/09-job.png" width="430" alt="定时任务" /> | <img src="docs/images/10-file.png" width="430" alt="文件中心" /> |
| **暗色主题** | **主题设置** |
| <img src="docs/images/11-dashboard-dark.png" width="430" alt="暗色主题" /> | <img src="docs/images/12-theme-drawer.png" width="430" alt="主题设置" /> |

</details>

<details>
<summary>展开内容门户截图（首页 / 栏目 / 文章详情 / 移动端）</summary>

| 门户首页 | 栏目列表 |
|:---:|:---:|
| <img src="docs/images/25-portal-home.png" width="430" alt="门户首页" /> | <img src="docs/images/26-portal-category.png" width="430" alt="栏目列表" /> |
| **文章详情** | **移动端** |
| <img src="docs/images/27-portal-article.png" width="430" alt="文章详情" /> | <img src="docs/images/28-portal-mobile.png" width="200" alt="移动端首页" /> |

</details>

## 技术栈

| 层 | 选型 |
|---|---|
| 运行时 | JDK 8 / 11 / 17（编译 `release=8`，同一 jar 通用） |
| 后端 | Spring Boot 2.7.18 · Spring MVC · Spring Validation |
| 认证 | Sa-Token 1.37（后台 / 会员双账号体系，两套 Token） |
| 持久层 | MyBatis-Plus 3.5.3.2 · HikariCP · Flyway 7.15 |
| 缓存 | Caffeine（默认）/ Redis（可选，`lx.redis.enabled`） |
| 文档 | SpringDoc 1.7 + Knife4j 4.4 |
| 工具 | Hutool 5.8 · Lombok · Velocity 2.3（代码生成模板）· Thumbnailator 0.4.8 |
| 前端 | Vue 3.5 · Vite 5 · Element Plus 2.8 · Pinia 2 · Vue Router 4 · axios |
| 门户 | Nuxt 3.21 · Vue 3.5 · Nitro 2（SSR，纯 CSS，无 UI 框架） |
| 移动端 | Vue 3.5 · Vite 5（H5，hash 路由，无 UI 框架） |
| 数据库 | MySQL 5.7 / 8.0（首发，主支持）· PostgreSQL 16（迁移脚本齐全，已实测）· 达梦 DM8（脚本与适配已就绪，未实机验证）· 人大金仓（未开始） |

依赖版本统一收口在 [`lx-dependencies/pom.xml`](lx-dependencies/pom.xml)，逐项用途见 [docs/22-dependencies.md](docs/22-dependencies.md)。

## 快速开始

**环境要求**：JDK 8+、Maven 3.6+、Node 18+（后台 / 门户 / 移动端）、MySQL 5.7 或 8.0；用 PostgreSQL 16 时改三个环境变量即可（见「配置说明」）。

```bash
# 1. 建库建号（先把 init-db.sql 里的 CHANGE_ME 换成真实密码）
mysql -uroot -p < deploy/sql/init-db.sql

# 2. 构建并启动后端
mvn -DskipTests package
DB_PORT=3306 DB_PASSWORD=<你的密码> java -jar lx-boot/target/lingxiao.jar

# 3. 启动后台前端（另开终端）
cd lx-ui-admin
npm ci
npm run dev

# 4. 启动内容门户（可选，在仓库根目录另开终端）
cd lx-ui-portal
npm install
npm run dev

# 5. 启动移动端 H5（可选，另开终端）
cd lx-ui-mobile
npm install
npm run dev
```

打开 <http://127.0.0.1:5173>，用 `admin / admin123` 登录。业务表由 Flyway 在首次启动时自动创建。

门户在 <http://127.0.0.1:3000>，只展示已发布内容；默认站点标识 `main`，
需在后台「CMS → 站点」建好同 `siteKey` 的站点并发布文章。
`/api/**` 由门户 Nitro 代理到 `NUXT_BACKEND_BASE`（默认 `http://127.0.0.1:8080`）。

> Windows PowerShell 里设置环境变量用 `$env:DB_PORT="3306"`。
> 想跳过逐条迁移、直接拿到带菜单和参数的完整数据，可以导入版本快照
> [`deploy/sql/lingxiao-1.4.0.sql`](deploy/sql/lingxiao-1.4.0.sql)。

**部署**：`deploy/` 提供生产配置、Linux / Windows 启停脚本、systemd 单元、Nginx 示例与发布包组装脚本，见 [deploy/README.md](deploy/README.md)。

## 配置说明

配置分三层，优先级从高到低：**命令行参数 / 环境变量 → `application*.yml` → 后台运行期参数（`sys_config`）**。数据源、端口、模块开关改了要重启；运行期参数保存即生效。

### 1. 配置文件与启动方式

| 文件 | 用途 |
|---|---|
| `lx-boot/src/main/resources/application.yml` | jar 内默认值：端口、数据源默认、模块开关、文件、CMS 扫描、任务线程池 |
| `deploy/config/application-prod.yml` | 生产模板：全部外部化、优雅停机、关生成器与接口文档、日志落文件 |
| `lx-boot/src/main/resources/application-postgresql.yml` | PostgreSQL 连接模板（驱动 / URL / `lx.db.vendor`） |
| `lx-boot/src/main/resources/application-dm.yml` | 达梦模板（`spring.flyway.enabled=false`，建表走整库脚本） |

```bash
java -jar lingxiao.jar                                      # 默认（MySQL）
java -jar lingxiao.jar --spring.profiles.active=prod         # 加载外置 config/application-prod.yml
java -jar lingxiao.jar --spring.profiles.active=postgresql   # PostgreSQL 模板

# 切 PostgreSQL（复用 prod 模板）
DB_DRIVER=org.postgresql.Driver \
DB_URL='jdbc:postgresql://127.0.0.1:5432/lingxiao?stringtype=unspecified' \
DB_VENDOR=postgresql \
DB_PASSWORD=<密码> \
java -jar lingxiao.jar --spring.profiles.active=prod
```

- 外置 `config/` 目录优先于 jar 内同名文件；命令行参数优先级最高，如 `--server.port=9090`。
- 迁移目录按厂商自动选择：MySQL 用 `db/migration/<module>/`，PostgreSQL 用 `db/migration-postgresql/<module>/`，达梦用 `db/migration-dm/<module>/`；同一份代码不混用。
- MySQL 已有库的迁移记录在 `flyway_schema_history`，PG / 达梦各用独立表名，互不影响。

### 2. 环境变量

**后端：数据源与运行**

| 变量 | 默认 | 说明 |
|---|---|---|
| `DB_HOST` / `DB_PORT` | `127.0.0.1` / `3307` | 数据源地址；标准 MySQL 端口改成 `3306`（prod 模板默认 3306） |
| `DB_NAME` / `DB_USER` | `lingxiao` / `lingxiao` | 库名与账号 |
| `DB_PASSWORD` | 开发默认值 | 生产必填；prod 模板不提供默认值 |
| `DB_DRIVER` | `com.mysql.cj.jdbc.Driver` | PG 用 `org.postgresql.Driver`，达梦用 `dm.jdbc.driver.DmDriver` |
| `DB_URL` | 由 host / port / name 拼装 | 只有生产需要；显式给完整 JDBC URL（PG 要带 `stringtype=unspecified`） |
| `DB_VENDOR` | 空 | 空 = 按 JDBC 元数据识别（`mysql` / `postgresql` / `dm` / `kingbase`）；识别不出直接启动失败，不猜 |
| `DB_POOL_SIZE` / `DB_MIN_IDLE` | `20` / `5` | prod 连接池上限 / 空闲下限 |
| `REDIS_HOST` / `REDIS_PORT` / `REDIS_PASSWORD` / `REDIS_DB` | `127.0.0.1` / `6379` / 空 / `0` | 仅当 `lx.redis.enabled=true` 时使用 |
| `LX_REDIS_ENABLED` | `false` | Redis 总开关：会话与验证码是否落 Redis（多实例部署时打开） |
| `SERVER_PORT` | `8080` | 后端端口 |
| `LX_CAPTCHA_ENABLED` | `true` | 图形验证码总闸（后台与会员共用），关闭后不再校验 |
| `LX_APP_NAME` / `LX_APP_NAME_EN` / `LX_APP_VERSION` | 取自 `application.yml` | 私有化改品牌，前端无需重新构建 |
| `LX_FILE_PATH` | `./data/upload` | 本地存储目录（prod） |
| `LX_LOG_FILE` | `./logs/lingxiao.log` | 日志文件（prod） |

**内容门户（Nuxt）**

| 变量 | 默认 | 说明 |
|---|---|---|
| `NUXT_BACKEND_BASE` | `http://127.0.0.1:8080` | Nitro 把 `/api/**` 代理到这里，浏览器不直连后端 |
| `NUXT_PUBLIC_SITE_KEY` | `main` | 门户默认站点标识，须与后台 CMS 站点 `siteKey` 一致 |
| `NUXT_PUBLIC_SITE_URL` | `http://127.0.0.1:3000` | 站点绝对地址，用于 canonical / og:url / sitemap |
| `NUXT_PUBLIC_PAGE_SIZE` | `9` | 列表每页条数（接口上限 50） |
| `PORT` | `3000` | 门户进程端口 |

**移动端 H5（Vite）**

| 变量 | 默认 | 说明 |
|---|---|---|
| `VITE_API_BASE` | 空 | 空 = 与页面同源请求 `/api/**`；前后端不同域时才需要填 |

### 3. 模块开关

关闭 = **Bean 不装配、接口 404、该模块迁移不执行、菜单不下发、前端路由隐藏**，不是“运行时返回空列表”。

| 配置键 | 默认 | 关闭后的效果 |
|---|---|---|
| `lx.module.modules.job.enabled` | `true` | 定时任务接口 404，菜单落占位页；已建任务与日志不动 |
| `lx.module.modules.generator.enabled` | `true`（prod 默认 `false`） | `/api/admin/tool/gen/**` 404 |
| `lx.module.modules.cms.enabled` | `true` | CMS 后台与 `/api/portal/cms/**` 404，`cms_*` 不迁移 |
| `lx.module.modules.member.enabled` | `true` | `/api/app/**` 与 `/api/admin/member/**` 404，`mem_*` 不迁移 |
| `lx.module.modules.workflow.enabled` | `false` | 工作流接口 404，Flowable 引擎不启动，`ACT_*` / `wf_*` 都不建 |
| `lx.module.i18n.enabled` | `true` | 多语言接口 404，`i18n_*` 不迁移，文案回退资源包 |
| `lx.module.modules.demo.enabled` | `false` | 演示模块不装配（用于验证关闭态） |

`system` 与 `file` 是基座必需，没有开关。

> 注意区分两级：`lx.module.modules.member.enabled` 是**模块开关**（关闭后接口 404、`mem_*` 不迁移）；后台参数 `mem.enabled` 是**运行期总开关**（接口仍在，返回 1003「会员功能已关闭」）。评论、消息开关同属后者。

### 4. 基础设施参数

这些参数改的是进程行为，统一放在 `application.yml`，不走 `sys_config`。

| 配置键 | 默认 | 说明 |
|---|---|---|
| `lx.db.vendor` | 空 | 空 = 自动识别；MySQL 可不配，走代理层时建议显式写 |
| `lx.redis.enabled` | `false` | `true` = Sa-Token 会话与验证码落 Redis，支持多实例；切换需重启 |
| `lx.captcha.enabled` | `true` | 验证码总闸，生产不要关 |
| `lx.file.storage` | `local` | 当前实现为本地磁盘，对象存储通过 `StorageService` 扩展 |
| `lx.file.local-path` | `./data/upload` | 本地存储根目录，相对路径按进程工作目录解析 |
| `lx.file.max-size-mb` | `10` | 单文件上限；运行期参数 `sys.file.uploadMaxMb` 优先于它 |
| `lx.file.thumb-size` / `lx.file.medium-size` | `160` / `800` | 图片变体最长边（px） |
| `lx.file.max-pixels` | `20000000` | 超过只入库宽高、不生成变体，防解压炸弹 |
| `lx.cms.schedule-scan-interval-ms` | `30000` | 定时发布扫描间隔 |
| `lx.cms.schedule-scan-initial-delay-ms` | `15000` | 启动后首轮扫描延迟 |
| `lx.cms.schedule-batch-size` | `200` | 单轮最多发布篇数 |
| `lx.cms.version-keep` | `30` | 每篇文章保留的历史版本数 |
| `lx.job.pool-size` | `4` | 调度线程池大小 |
| `lx.job.lock-timeout-seconds` | `600` | 集群锁超时；必须大于最长任务执行时间 |
| `lx.job.shutdown-wait-seconds` | `10` | 停机时等待在跑任务完成 |
| `sa-token.timeout` | `43200` | 后台 Token 有效期（秒，12 小时） |
| `spring.servlet.multipart.max-file-size` / `max-request-size` | `10MB` / `20MB` | 单文件 / 单请求上限 |
| `springdoc.api-docs.enabled` / `springdoc.swagger-ui.enabled` | `true` | 生产关掉（prod 模板已关） |
| `knife4j.production` | `false` | `true` = 屏蔽 `/doc.html` |

### 5. 运行期参数（后台「系统管理 → 参数设置」）

共 38 项，保存在 `sys_config`，保存即生效、不用重启。参数值有类型与控件（开关 / 下拉 / 数字），格式不对会被表单拦住。

**后台账号与安全**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `sys.account.captchaEnabled` | `true` | 后台登录是否校验图形验证码 |
| `sys.account.maxRetryCount` | `5` | 连续失败多少次锁定账号 |
| `sys.account.lockMinutes` | `10` | 锁定时长（分钟） |
| `sys.account.passwordPolicy` | `basic` | 密码强度：`off` / `basic`（≥8 位字母+数字）/ `strong`（≥10 位含大小写与符号） |
| `sys.account.multiDeviceLogin` | `false` | `false` = 新登录踢掉旧会话；`true` = 多端同时在线 |

**日志、文件与工具**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `sys.log.keepDays` | `180` | 操作日志 / 登录日志保留天数 |
| `sys.file.uploadMaxMb` | `10` | 上传大小上限（MB） |
| `sys.job.logKeepDays` | `30` | 任务执行日志保留天数 |
| `sys.editor.type` | `wangeditor-next` | 富文本引擎：`wangeditor-next` / `ueditor-plus` |
| `sys.gen.author` | `lingxiao` | 代码生成模板里的作者名 |

**会员开关**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `mem.enabled` | `true` | 会员运行期总开关；关闭后门户会员入口隐藏，会员接口返回 1003「会员功能已关闭」 |
| `mem.comment.enabled` | `true` | 门户评论开关；关闭后评论区降级、提交返回 1003 |
| `mem.message.enabled` | `true` | 站内消息开关；关闭后消息接口返回 1003，页头角标与入口隐藏 |

<details>
<summary>展开会员安全、注册与第三方登录参数（21 项）</summary>

**会员账号安全**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `mem.security.captchaEnabled` | `true` | 会员注册 / 登录 / 找回是否要验证码（仍受 `lx.captcha.enabled` 总闸约束） |
| `mem.security.passwordPolicy` | `basic` | 会员密码强度，取值同后台 |
| `mem.security.captchaMaxAttempts` | `3` | 同一验证码允许尝试次数 |
| `mem.account.maxRetryCount` | `5` | 会员登录失败锁定阈值 |
| `mem.account.lockMinutes` | `10` | 会员锁定时长（分钟） |
| `mem.account.multiDeviceLogin` | `false` | 会员是否允许多端在线 |
| `mem.account.loginRateLimitCount` | `30` | 登录限流：窗口内最大次数 |
| `mem.account.loginRateLimitMinutes` | `10` | 登录限流窗口（分钟） |

**注册与找回密码**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `mem.register.mobileRequired` | `false` | 注册是否必填手机号 |
| `mem.register.emailRequired` | `false` | 注册是否必填邮箱 |
| `mem.register.resetCodeExpireMinutes` | `10` | 找回密码验证码有效期 |
| `mem.register.rateLimitCount` | `5` | 注册限流次数 |
| `mem.register.rateLimitMinutes` | `10` | 注册限流窗口 |
| `mem.register.resetRateLimitCount` | `5` | 找回密码限流次数 |
| `mem.register.resetRateLimitMinutes` | `10` | 找回密码限流窗口 |

**换绑手机 / 邮箱**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `mem.account.contactCodeExpireMinutes` | `10` | 换绑验证码有效期 |
| `mem.account.contactRateLimitCount` | `5` | 换绑限流次数 |
| `mem.account.contactRateLimitMinutes` | `10` | 换绑限流窗口 |

**第三方登录**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `mem.oauth.enabled` | `false` | 第三方登录总开关；关闭时门户隐藏全部按钮 |
| `mem.oauth.autoRegister` | `true` | 首次第三方登录是否自动建会员账号 |
| `mem.oauth.portalBaseUrl` | `http://127.0.0.1:3000` | 回调后跳回的门户地址，生产改成真实域名 |

</details>

**门户语言寻址（多语言模块）**

| 参数键 | 默认 | 说明 |
|---|---|---|
| `portal.i18n.mode` | `path` | `path` = `/en/article/1`；`query` = `?lang=en`；`cookie` = 只认 Cookie |
| `portal.i18n.defaultLang` | `zh-CN` | 默认语言；改成 `en-US` 就是英文站 |
| `portal.i18n.defaultLangInPath` | `false` | `false` = 默认语言不带前缀（`/article/1`）；`true` = 强制 `/zh-cn/...` |
| `portal.i18n.langs` | `zh-CN,en-US` | 门户对外语言列表；不在列表里的语言直接 404 |

> 第三方登录的平台与凭据在后台「会员管理 → 渠道配置」维护，不在 `sys_config` 里；短信 / 邮件通道同样在该页面切换（`dev` 只写日志，`prod` 走部署方提供的实现）。

### 6. 生产上线要点

- 用 `--spring.profiles.active=prod`，并显式设置 `DB_PASSWORD`；prod 模板不会再给默认密码。
- 生成器、接口文档、SQL 日志在 prod 模板里已关闭；若要排查问题再临时打开。
- 工作流默认关闭，需要时显式设 `lx.module.modules.workflow.enabled=true`，并确认库账号有建表权限（`ACT_*` 由引擎自建）。
- 多实例部署把 `lx.redis.enabled` 打开，否则会话只在单机有效。
- 升级前备份数据库；`sys_config` 与 `flyway_schema_history` 不要手工改。

## 目录结构

```text
lingxiao/
├─ lx-dependencies/          # BOM：所有依赖版本的唯一入口
├─ lx-common/                # 纯契约与工具，不依赖 Servlet
│  ├─ lx-common-core         #   R / 错误码 / 业务异常 / 分页
│  ├─ lx-common-mybatis      #   基础实体、字段自动填充、分页
│  ├─ lx-common-security     #   Sa-Token 双账号、登录上下文
│  ├─ lx-common-web          #   全局异常、Jackson、CORS
│  ├─ lx-common-redis        #   可选 Redis 装配
│  └─ lx-common-log          #   操作日志切面
├─ lx-framework/             # 自动装配、拦截器、模块开关
├─ lx-modules/               # 业务模块（可插拔）
│  ├─ lx-module-system       #   认证 / 用户 / 角色 / 菜单 / 字典 / 参数 / 日志
│  ├─ lx-module-file         #   文件与图片管线
│  ├─ lx-module-job          #   定时任务（Spring Task + 数据库锁）
│  ├─ lx-module-cms         #   内容管理（站点 / 栏目 / 文章 / 模型 / 单页 / 导航 / 区块 / 模板）
│  ├─ lx-module-member       #   会员（账号 / 安全 / 互动 / 评论 / 第三方登录 / 渠道配置）
│  ├─ lx-module-i18n         #   多语言（数据库语言包 / 翻译工作台 / 发布回滚）
│  ├─ lx-module-workflow     #   工作流（Flowable：流程定义 / 待办 / 同意驳回 / 撤回）
│  ├─ lx-module-generator    #   代码生成（开发期，生产可关）
│  └─ lx-module-demo         #   可选模块关闭态验证（默认关闭）
├─ lx-api/lx-admin-api/      # /api/admin 的 DTO 与契约
├─ lx-boot/                  # 启动类、配置、打包
├─ lx-ui-admin/              # Vue3 + Element Plus 后台前端
├─ lx-ui-portal/             # Nuxt3 内容门户（SSR，只读门户接口 + 会员接口）
├─ lx-ui-mobile/             # 移动端 H5（Vue3 + Vite：登录 / 待办 / 发起 / 我发起 / 已办 / 详情）
├─ deploy/                   # SQL、启停脚本、Nginx、发布包组装
├─ tools/sql-convert/        # MySQL 迁移转 PostgreSQL / 达梦的转换脚本
└─ docs/                     # 设计文档与施工记录
```

> 接手开发先读仓库根的 [`AGENTS.md`](AGENTS.md)：先读哪些文档、硬约束、编号段与交付前检查都在里面。

## 接口一览

```text
/api/admin/auth/**                      验证码 / 登录 / 登出 / 当前用户 / 菜单树 / 改密
/api/admin/system/user|role|menu|dept|post|dict|config|notice
                                        增删改查 + 授权 + 重置密码
/api/admin/system/oper-log|login-log    操作日志 / 登录日志
/api/admin/monitor/online|server|cache  在线用户 / 服务监控 / 缓存监控
/api/admin/monitor/job/**               定时任务与执行日志
/api/admin/cms/**                        站点 / 栏目 / 文章 / 标签 / 模型 / 单页 / 导航 / 区块 / 轮播 / 模板
/api/portal/cms/**                      门户只读接口（站点 / 栏目 / 文章 / 标签 / 单页 / 导航 / 区块 / 搜索 / 预览）
/api/admin/member/**                     会员管理 / 渠道配置 / 评论审核 / 第三方登录 / 站内消息（v1.2 模块）
/api/app/**                              会员注册 / 登录 / 找回 / 个人中心（含头像上传 / 登录设备） / 收藏点赞 / 评论 / 第三方登录 / 站内消息
/api/admin/i18n/**                       语言 / 翻译 / 语言包（v1.4 模块）
/api/portal/i18n/**                     门户公开语言包（含门户语言寻址配置）
/api/admin/workflow/**                   流程定义 / 表单 / 待办 / 已办 / 实例 / 消息 / 催办 / 委托（v1.5 模块）
/api/admin/tool/gen/**                  代码生成
/api/admin/file/**                      上传 / 秒传 / 列表 / 改名 / 下载
/api/file/{fileId}                      公开访问（?size=thumb|medium）
/doc.html                               Knife4j 接口文档
```

统一响应体 `{ code, msg, data }`：`0` 成功，`1xxx` 通用与参数，`2xxx` 认证与账号，`3xxx` 文件，`9xxx` 系统错误。请求头 `lx-platform-token` 携带 Token。

## 文档

| 文档 | 内容 |
|---|---|
| [17-v1-plan.md](docs/17-v1-plan.md) | v1.0 执行基线：范围、表结构、里程碑 |
| [01-architecture.md](docs/01-architecture.md) | 总体架构与技术选型 |
| [04-permission.md](docs/04-permission.md) | 双权限体系与数据范围 |
| [06-modularity.md](docs/06-modularity.md) | 三层模块开关与 SPI |
| [14-multi-database.md](docs/14-multi-database.md) | 多数据库兼容与信创路线 |
| [20-cms-embed-plan.md](docs/20-cms-embed-plan.md) | CMS 模块嵌入：边界、契约、实施记录 |
| [21-build-log.md](docs/21-build-log.md) | 施工记录：每一轮的决策、验证与踩坑 |
| [22-dependencies.md](docs/22-dependencies.md) | 依赖台账：版本、用途、升级规则 |
| [26-testing-ci.md](docs/26-testing-ci.md) | 单测覆盖清单与 CI 矩阵 |
| [27-github-onboarding.md](docs/27-github-onboarding.md) | 换机器继续开发：建库、启动、排错 |
| [28-third-party-login.md](docs/28-third-party-login.md) | 第三方登录预留：绑定表、头像处理、边界 |
| [29-portal-api.md](docs/29-portal-api.md) | CMS 门户接口契约：路径、参数、可见性、字段与缓存建议 |
| [30-member-embed-plan.md](docs/30-member-embed-plan.md) | 会员模块嵌入：双账号隔离、注册登录、安全与渠道配置 |
| [31-portal-frontend.md](docs/31-portal-frontend.md) | 门户前端：页面、代理、SEO、验收与踩坑 |
| [15-i18n.md](docs/15-i18n.md) / [23-i18n-plan.md](docs/23-i18n-plan.md) | 多语言总体设计与落地方案：数据库语言包、翻译工作台、内容翻译 |
| [AGENTS.md](AGENTS.md) | 仓库约定：先读什么、硬约束、编号段、交付前检查 |

## 路线图

| 版本 | 内容 | 状态 |
|---|---|---|
| v1.0 | 后台基座：权限、文件、任务、监控、生成器、部署 | ✅ 已完成 |
| v1.1 | 多语言 L1（界面双语）、CMS 模块嵌入（后台链路 + 门户 API + 素材选择器） | ✅ 已完成 |
| v1.2 | 会员体系（注册 / 登录 / 个人中心 / 安全补口 / 渠道配置 / 收藏点赞 / 评论审核 / 第三方登录 / 站内消息） | ✅ 已完成 |
| v1.3 | Nuxt3 内容门户（首页 / 栏目 / 详情 / 搜索 / 会员中心 / SEO）+ 交付脚本与 CI 覆盖 | ✅ 已完成 |
| v1.4 | 国际化与审批版：数据库语言包、CMS 模板、工作流四刀（表单 / 会签 / 审核 / 消息 / 委托）、移动端 H5 | ✅ 已完成 |
| v1.5 | 多数据库：方言底座、业务 SQL 去方言化、PostgreSQL 16 迁移与实测 | ✅ 已完成 |
| — | 达梦 DM8：迁移脚本与适配代码已交付，未实机验证 | ⏸ 暂停 |
| v2.0 | SaaS 多租户 | 规划中 |

> 当前进度、遗留与下一步以 [docs/13-roadmap.md](docs/13-roadmap.md) §12 为准。

## 参与贡献

欢迎提 Issue 和 PR。提交前请先读仓库根的 [`AGENTS.md`](AGENTS.md)，并确认：

```bash
mvn -B -ntp test                            # 单测不依赖 MySQL / Redis
cd lx-ui-admin && npm run build             # 后台前端构建
node scripts/check-i18n-keys.mjs            # 后台中英文案键集合一致
cd ../lx-ui-portal && npm run build         # 动了门户时
```

代码风格沿用现有模块：Java 4 空格缩进、类与公开方法写中文 Javadoc；前端 2 空格、组合式 API + `<script setup>`；每个模块目录有 `README.md` 说明职责边界。

## 致谢

- [RuoYi](https://gitee.com/y_project/RuoYi-Vue) —— 后台模型与工程习惯的起点
- [Spring Boot](https://spring.io/projects/spring-boot) · [MyBatis-Plus](https://baomidou.com) · [Sa-Token](https://sa-token.cc) · [Hutool](https://hutool.cn)
- [Vue](https://vuejs.org) · [Element Plus](https://element-plus.org) · [Vite](https://vitejs.dev) · [Pinia](https://pinia.vuejs.org)
- [Knife4j](https://doc.xiaominfo.com) · [wangEditor](https://www.wangeditor.com) · [UEditor Plus](https://open-doc.modstart.com/ueditor-plus/)

## 许可

[MIT](LICENSE) © 2026 hunterlr。可自由使用、修改、商用与二次分发，只需在副本中保留版权声明与许可声明。

第三方依赖（Maven / npm）沿用各自的许可证，不在本协议范围内；其中 MySQL 驱动
`mysql-connector-j` 为 GPLv2 + Universal FOSS Exception，随依赖引入，不并入本项目代码。

---

<div align="center">

如果这个项目对你有帮助，欢迎点一个 ⭐ Star

</div>
