# 08 · 工作流设计

> 选型：**Flowable 6.8.0 内嵌**（JDK 8 兼容），通过 `WorkflowEngine` SPI 隔离引擎。Boot 3 / JDK 17 线可切换 Flowable 7。
> 目标：覆盖 80% 审批场景（串行、并行、会签、或签、条件、加签、转办、委托、退回、撤回），复杂 BPMN 后置。

---

## 1. 为什么是 Flowable 6.8

| 候选 | JDK 8 | BPMN | 生态 | 结论 |
|---|---|---|---|---|
| Flowable 6.8 | ✅ | ✅ | 国内案例多、文档全 | **选它** |
| Flowable 7 | ❌（JDK 17） | ✅ | 新 | Boot3 线再用 |
| Camunda 7 | ✅ | ✅ | 强，但商业许可需注意 | 备选 |
| Activiti 7 | 部分 | ✅ | 社区活跃度下降 | 不选 |
| 自研 | ✅ | 有限 | 可控但成本高 | 不首发 |

**封装原则：**

- 业务代码只依赖 `WorkflowEngine` 接口，不直接注入 `RuntimeService` / `TaskService`。
- 流程定义、任务、变量、历史的查询统一走 `WorkflowQueryService`。
- 未来换引擎只改 `FlowableEngineAdapter`，不动业务。

```java
public interface WorkflowEngine {
    String start(StartProcessCmd cmd);
    void complete(CompleteTaskCmd cmd);
    void reject(RejectTaskCmd cmd);
    void transfer(TransferTaskCmd cmd);
    void addSign(AddSignCmd cmd);
    void withdraw(String processInstanceId, Long operatorId);
    Page<TaskVO> pageTodo(TaskQuery query);
    Page<TaskVO> pageDone(TaskQuery query);
    Page<InstanceVO> pageMine(TaskQuery query);
    DiagramVO diagram(String processInstanceId);
}
```

---

## 2. 架构

```mermaid
flowchart TB
  subgraph 设计端
    D1["bpmn-js 流程设计器"]
    D2["form-create 表单设计器"]
  end

  subgraph 应用层
    A1["流程定义"]
    A2["流程实例"]
    A3["任务办理"]
    A4["表单服务"]
    A5["业务适配"]
  end

  subgraph 引擎层
    E1["WorkflowEngine SPI"]
    E2["Flowable 6.8 Adapter"]
    E3["ACT_* 表"]
  end

  subgraph 业务
    B1["CMS 内容审核"]
    B2["会员投稿"]
    B3["请假 / 报销 / 工单"]
  end

  D1 --> A1
  D2 --> A4
  A1 --> E1
  A2 --> E1
  A3 --> E1
  A5 --> B1 & B2 & B3
  E1 --> E2 --> E3
  B1 --> A5
  B2 --> A5
  B3 --> A5
```

---

## 3. 能力矩阵

| 能力 | 优先级 | 说明 |
|---|---|---|
| 流程分类 | P1 | 分组、排序、可见范围 |
| BPMN 设计 | P0 | 开始 / 结束 / 用户任务 / 服务任务 / 网关 / 子流程 |
| 表单绑定 | P0 | 业务表单 / 动态表单 |
| 发起流程 | P0 | 选择流程、填表、保存草稿、提交 |
| 待办 / 已办 / 我发起 | P0 | 分页、筛选、批量 |
| 同意 / 驳回 | P0 | 意见、附件、驳回节点 |
| 撤回 | P1 | 下一节点未处理 |
| 加签 / 转办 / 委托 | P1 | 前加签、后加签、长期委托 |
| 会签 / 或签 | P1 | 比例、全部、任一 |
| 条件分支 | P1 | 表达式、默认分支 |
| 抄送 | P1 | 已读 / 未读 |
| 催办 / 超时 | P1 | 站内信 / 短信 / 邮件 |
| 流程图追踪 | P1 | 高亮当前与历史 |
| 流程版本 | P1 | 新旧实例隔离 |
| 代理规则 | P2 | 时间段、流程范围 |
| 移动审批 | P1 | uni-app |
| 打印 / 导出 | P2 | 审批单 PDF |
| 流程监控 | P1 | 实例、耗时、积压 |

---

## 4. 审批模式

| 模式 | 场景 | 实现 |
|---|---|---|
| 串行 | 一级一级审批 | 顺序用户任务 |
| 并行 | 多部门同时审 | 并行网关 + 多任务 |
| 会签 | 全部 / 比例通过 | 多实例 `completionCondition` |
| 或签 | 任一人通过即可 | 多实例 + 任一完成 |
| 条件 | 金额 / 类型走不同分支 | 排他网关 + 表达式 |
| 加签 | 审批中临时加人 | 前加签 / 后加签任务 |
| 转办 | 把任务交给别人 | 改 assignee + 记录 |
| 委托 | 一段时间内代审 | 委托规则 + 任务分配监听 |
| 退回 | 回到上一节点 / 指定节点 | 跳转 + 状态重置 |
| 撤回 | 发起人收回 | 删除后续任务 / 跳回 |
| 催办 | 提醒当前处理人 | 消息 + 记录 |
| 抄送 | 知会 | 抄送表 + 消息 |

**驳回策略（三选一，流程级配置）：**

1. 驳回到发起人：流程结束，业务状态改为驳回。
2. 驳回到上一节点：上一节点重新审批。
3. 驳回到指定节点：需权限与原因。

> 驳回必须写 `wf_task_ext`，保留原任务、意见、操作人，不能物理删除历史。

---

## 5. 表单引擎

### 5.1 两种表单

| 类型 | 适用 | 存储 |
|---|---|---|
| 业务表单 | 结构稳定、强校验、与业务表强绑定 | 业务表 + 流程变量 |
| 动态表单 | 流程自定义、低代码、变化频繁 | `wf_form` + `wf_form_field` + JSON |

### 5.2 动态表单 Schema

```json
{
  "fields": [
    {
      "key": "amount",
      "label": "金额",
      "type": "number",
      "required": true,
      "min": 0,
      "max": 100000,
      "permissions": { "apply": "edit", "manager": "read", "finance": "edit" }
    },
    {
      "key": "reason",
      "label": "事由",
      "type": "textarea",
      "required": true,
      "maxLength": 500
    }
  ],
  "rules": [
    { "if": "amount > 5000", "then": "require(managerApproval)" }
  ]
}
```

- 字段权限：按节点 / 角色控制可编辑、只读、隐藏。
- 联动：条件显示、必填、赋值。
- 校验：前端 + 后端双校验，后端为准。
- 版本：表单发布后生成版本，历史实例按旧版本渲染。

### 5.3 业务表单适配

```java
public interface BusinessFormHandler {
    String businessType();
    Object load(String businessId);
    void save(String businessId, Object formData);
    void onStarted(String businessId, String processInstanceId);
    void onCompleted(String businessId, String result, String comment);
    void onCanceled(String businessId, String reason);
}
```

- `businessType`：`cms_content`、`member_contribute`、`leave`、`ticket`。
- 业务模块实现 Handler，工作流模块只负责调用。
- 完成回调必须幂等（`wf_business.status` 判重）。

---

## 6. 数据模型

### 6.1 Flowable 自带表

```text
ACT_RE_*       流程定义 / 部署
ACT_RU_*       运行时实例 / 任务 / 变量
ACT_HI_*       历史实例 / 任务 / 变量 / 意见
ACT_GE_*       通用属性 / 字节数组
ACT_ID_*       用户 / 组（可不用，接 sys_*）
```

建议：

- Flowable 使用独立数据源 / schema（可选），避免与业务表混在一起。
- `ACT_ID_*` 不使用，用户 / 组通过 `IdentityService` 适配 `sys_user` / `sys_role`。
- 历史级别 `audit`（默认），需要精简时改 `activity`。

### 6.2 业务扩展表

| 表 | 说明 |
|---|---|
| `wf_form` | 表单定义 |
| `wf_form_field` | 表单字段 |
| `wf_form_version` | 表单版本 |
| `wf_business` | 业务与流程实例绑定 |
| `wf_task_ext` | 加签 / 转办 / 意见 / 操作记录 |
| `wf_cc` | 抄送 |
| `wf_delegate` | 委托规则 |
| `wf_urge` | 催办 |
| `wf_template` | 审批单打印模板 |

`wf_business`：

```sql
CREATE TABLE wf_business (
  id                  bigint      NOT NULL AUTO_INCREMENT,
  tenant_id           bigint      NOT NULL DEFAULT 0,
  business_type       varchar(64) NOT NULL,
  business_id         bigint      NOT NULL,
  process_key         varchar(128) NOT NULL,
  process_instance_id varchar(64) DEFAULT NULL,
  status              varchar(20) NOT NULL DEFAULT 'running',
  create_by           bigint      DEFAULT NULL,
  create_time         datetime    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  update_time         datetime    DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_business (tenant_id, business_type, business_id),
  KEY idx_instance (process_instance_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```

---

## 7. 与业务集成（以 CMS 审核为例）

```mermaid
sequenceDiagram
  participant E as 编辑
  participant C as CMS
  participant W as Workflow
  participant A as 审核员
  participant DB as MySQL

  E->>C: 提交审核
  C->>C: 校验内容状态 / 锁版本
  C->>W: start(processKey=cms_audit, businessKey=cms:123)
  W->>DB: 写 ACT_RU_* + wf_business
  W-->>C: processInstanceId
  C->>DB: cms_content.status=pending
  W->>A: 生成待办
  A->>W: 同意 + 意见
  W->>C: onCompleted(businessId=123, result=approved)
  C->>DB: status=published, version+1
  C->>C: 发 ContentPublishedEvent
  W-->>A: 待办完成
```

**关键点：**

- `businessKey` 用 `{type}:{id}`，可反查。
- 业务状态由业务模块维护，工作流不直接改 `cms_content`。
- 回调失败进入重试，不能出现“流程通过、内容没发布”。
- 审核中内容被修改：版本号校验，审批旧版本时提示“内容已变更，请重新审核”。

---

## 8. 移动端审批

- uni-app 分包 `pages/workflow`。
- 待办列表、详情、审批、附件、流程图。
- 消息推送：站内信 + 订阅消息 / App Push。
- 离线草稿：本地缓存意见，联网提交。
- 权限：与后台同一套 `sys_*` 权限码，移动端登录仍走 `lx-admin-token`（后台用户），不是会员 Token。

> 注意：移动审批是“后台用户”的能力，不要错误地用 `mem_user` 登录。若客户要求“会员也能提交某些流程”，单独设计“会员工单”入口，映射到会员域。

---

## 9. 权限

| 场景 | 控制 |
|---|---|
| 谁能发起 | 流程定义绑定角色 / 部门 / 用户 |
| 谁能审批 | 节点候选人 / 候选组 / 表达式 |
| 谁能查看 | 发起人、处理人、抄送人、流程管理员 |
| 谁能终止 | 流程管理员 + 审计 |
| 谁能设计 | `workflow:model:*` 权限 |
| 租户隔离 | Flowable `TENANT_ID_` + 业务 `tenant_id` |

- 候选人支持：用户、角色、部门、岗位、发起人上级、表单字段指定人。
- 审批人解析失败要有兜底（流程管理员），不能卡死。
- 代登录 / 代审批必须审计。

---

## 10. 运维

| 项 | 策略 |
|---|---|
| 流程部署 | 版本化，旧实例不受影响 |
| 流程迁移 | 提供实例迁移工具，谨慎使用 |
| 历史归档 | 按年归档 `ACT_HI_*`，保留查询入口 |
| 异步执行 | Flowable Async Executor，集群需配置 |
| 定时任务 | 超时提醒、自动审批、催办 |
| 监控 | 实例数、待办积压、平均耗时、失败率 |
| 告警 | 积压阈值、执行器失败、死信 |
| 备份 | 与业务库一起备份，恢复后校验实例状态 |

**表膨胀对策：**

- 历史级别按需调整。
- 定期归档已结束超过 N 个月的实例。
- 大附件不放 `ACT_GE_BYTEARRAY`，放文件中心，流程只存 `fileId`。
- 变量只存必要字段，避免大 JSON。

---

## 11. 风险与对策

| 风险 | 对策 |
|---|---|
| 业务绑定引擎 API | SPI 封装，业务只依赖接口 |
| 审批人解析失败 | 兜底管理员 + 告警 |
| 驳回 / 撤回状态错乱 | 状态机 + 操作日志 + 幂等 |
| 流程版本不兼容 | 实例按启动时版本执行，不强制升级 |
| 历史表过大 | 归档 + 精简历史级别 |
| 移动端与 PC 不一致 | 同一套 API + 同一套权限 |
| 多租户串流程 | `TENANT_ID_` + 业务上下文双重校验 |
| 表单字段变更 | 表单版本 + 历史快照 |

---

## 12. 交付节奏

| 阶段 | 内容 |
|---|---|
| P4-M1 | 流程定义、BPMN 设计器、发起、待办、同意 / 驳回 |
| P4-M2 | 会签 / 或签、条件分支、撤回、转办、加签 |
| P4-M3 | 动态表单、业务集成、CMS 审核 |
| P4-M4 | 移动审批、催办、流程图、监控 |
| P6 | 委托、代理、打印、实例迁移、历史归档 |

---

## 13. 第一刀施工方案（2026-11-28 定稿，可开工）

目标：**先把「发起 → 待办 → 同意 / 驳回 → 完结」这条闭环跑通**，且模块可关、关闭即不建表不下发菜单。
在线设计器、动态表单、会签 / 条件、CMS 审核接入都留到后面的刀。

### 13.1 范围与不做

| 做 | 不做（后续刀） |
|---|---|
| 流程定义：上传 BPMN XML、部署、列表 / 启停、删除；内置一个两级审批示例 | 在线 BPMN 设计器（bpmn-js） |
| 发起：选流程 + 标题 + 说明 + 指定审批人（示例流程两级） | 动态表单 / 业务表单绑定 |
| 我的待办 / 已办 / 我发起的（含进度时间线） | 会签、或签、条件分支、加签、转办、委托 |
| 同意 / 驳回（带意见）；驳回即终止 | 退回上一节点、驳回后重新提交 |
| 发起人撤回（下一节点未办理前） | 抄送、催办、超时提醒 |
| 模块开关：关闭后接口 404、菜单不下发、引擎不装配 | 移动端（uni-app）、流程图渲染 |

### 13.2 依赖与配置

```xml
<!-- lx-dependencies -->
<flowable.version>6.8.0</flowable.version>
<dependency>
  <groupId>org.flowable</groupId>
  <artifactId>flowable-spring-boot-starter-process</artifactId>
  <version>${flowable.version}</version>
</dependency>
```

```yaml
flowable:
  database-schema-update: true      # ACT_* 由引擎自建，Flyway 只管业务表
  async-executor-activate: false    # 第一刀不用异步任务
  history-level: audit
  idm:
    enabled: false                  # 不用 ACT_ID_*，用户/角色仍走 sys_*
  check-process-definitions: false  # 关闭目录扫描，只认手工部署
lx:
  module:
    modules:
      workflow:
        enabled: false              # 关闭时引擎不装配，ACT_* 不会建
```

- 与 Spring Boot 2.7.18 / JDK 8 官方兼容；固定 6.8.0，不用 7.x（7 要 JDK 17）。
- 共用主数据源与事务管理器，不另开数据源；Flowable 表与业务表同库。
- 首次构建需联网下载依赖（已确认 aliyun / Maven Central 均可访问）。

### 13.3 数据与接口

**业务表（`V46__workflow_schema.sql`，放 `db/migration/workflow/`）**

| 表 | 说明 |
|---|---|
| `wf_category` | 流程分类：`category_key / name / sort / status`，后台列表分组用 |
| `wf_process_def` | 部署缓存：`process_key / name / category_key / version / deployment_id / status / remark` |

- 审批意见直接用 Flowable 的 `ACT_HI_COMMENT`（`TaskService.addComment`），不另建表。
- `wf_business` / `wf_form*` / `wf_cc` / `wf_delegate` **第一刀不建**，等业务接入时再加。
- 迁移 `V46__workflow_schema.sql`、`V47__workflow_menu.sql`（菜单 6000 段 + 权限码 + 超管授权，幂等写法同现有模块）。

**SPI**

```java
public interface WorkflowEngine {
    String start(StartProcessCmd cmd);                       // 返回 processInstanceId
    void complete(String taskId, Long userId, String comment);
    void reject(String taskId, Long userId, String comment);
    void withdraw(String processInstanceId, Long userId);
    PageResult<TaskVO> pageTodo(Long userId, TaskQuery query);
    PageResult<TaskVO> pageDone(Long userId, TaskQuery query);
    PageResult<InstanceVO> pageMine(Long userId, TaskQuery query);
    InstanceDetailVO detail(String processInstanceId);
}
```

第一刀只实现以上方法；`transfer` / `addSign` / `diagram` 等留到后续刀，接口先不写，避免空实现。

**接口（`/api/admin/workflow/**`，权限码 `platform:workflow:*`）**

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/process/list` | 流程定义分页（按分类 / 关键字） |
| POST | `/process/import` | 上传 `.bpmn20.xml`，部署并写 `wf_process_def` |
| PUT | `/process/{id}/status` | 启停（停用后不可新发起，已运行实例不受影响） |
| DELETE | `/process/{id}` | 只有没有运行中实例时允许删部署 |
| POST | `/instance/start` | 发起：`processKey + title + remark + approver + approver2` |
| GET | `/instance/mine` | 我发起的（状态 / 当前节点 / 时间线） |
| GET | `/instance/{id}` | 详情：变量、任务历史、意见 |
| PUT | `/instance/{id}/withdraw` | 撤回，仅发起人且下一节点未办理 |
| GET | `/task/todo` | 我的待办 |
| GET | `/task/done` | 我的已办 |
| POST | `/task/{id}/complete` | 同意 + 意见 |
| POST | `/task/{id}/reject` | 驳回 + 意见（终止流程） |

**BPMN 约定（示例 `demo_leave.bpmn20.xml`）**

- 两级 userTask，`flowable:assignee="${approver}"` / `${approver2}`，发起时传变量；
- 流程 key `demo_leave`，名称「示例：两级审批」，模块启用且未部署时自动部署一次；
- 变量 `title` / `remark` / `initiator`（发起人 userId）。

### 13.4 后台页面

| 菜单 | 页面 | 关键交互 |
|---|---|---|
| 工作流 → 流程定义 | `workflow/process/index.vue` | 列表、上传 BPMN、启停、删除；显示版本与部署时间 |
| 工作流 → 我的待办 | `workflow/todo/index.vue` | 列表（标题 / 流程 / 发起人 / 到达时间）、办理弹窗（同意 / 驳回 + 意见） |
| 工作流 → 我发起的 | `workflow/mine/index.vue` | 列表、进度抽屉（时间线：节点 / 办理人 / 意见 / 时间）、撤回 |
| 工作流 → 我的已办 | `workflow/done/index.vue` | 列表 + 意见查看 |

- 审批人选择复用 `/api/admin/system/user/list`，只列启用用户；
- 所有按钮挂 `v-hasPerm`，后端 `@RequiresPermission` 双重校验；
- 中英文案同步（`page.workflow.*` / `menu.workflow*`）。

### 13.5 验收

```text
Flyway            全新库跑到 V47；关闭 workflow 时停在 V45，且无 ACT_* / wf_* 表
模块关闭态        /api/admin/workflow/** 404，菜单不下发，日志无 Flowable 启动
导入 + 发起       demo_leave 部署成功 -> 发起 -> 审批人待办 +1
同意              实例 completed，发起人「我发起的」状态正确，时间线两条
驳回              实例 rejected，发起人可见意见
撤回              下一节点未办理时 canceled；已办理时返回明确错误
越权              非审批人办理 403；非发起人撤回 403；停用流程不可发起
单测              状态机与权限（mock SPI），预计 +8~10 项
构建              mvn -o test 全绿；lx-ui-admin npm run build
```

### 13.6 风险与对策

| 风险 | 对策 |
|---|---|
| 首次构建要下载约 40 个 Flowable jar | 已确认 aliyun / central 可达；`lx-dependencies` 固定 6.8.0 |
| Flowable 自建 ACT_* 与 Flyway 冲突 | 引擎只管 ACT_*（`database-schema-update=true`），Flyway 只管 `wf_*`，互不扫描 |
| 模块关闭后 ACT_* 残留 | 关闭时引擎不装配、不建表；已建的 ACT_* 保留（重新开启数据不丢），文档写明 |
| 历史表增长快 | `history-level=audit`；第二刀加归档任务 |
| 驳回语义被误解 | 第一刀“驳回即终止”，不自动退回上一节点，按钮文案写明 |
| 审批人写死变量 | 第一刀用 `${approver}`；角色 / 部门审批人放第二刀 |

### 13.7 下一窗口启动提示词

```text
在仓库 E:\java\lingxiao 实现工作流第一刀（无表单审批闭环）。先读 docs/08-workflow.md
§13（方案与验收）、docs/06-modularity.md、AGENTS.md；不要重新设计选型。

开工自检：
1) git log -1 与 git status --porcelain：基线在 1f2afd4 之后、工作区干净；
2) mvn -o -B -ntp test 全绿（340 项 / 56 类）再动手；
3) 先输出方案并等确认：模块坐标与开关键、迁移编号（从 V46 起）、菜单与权限码、
   页面路由、SPI 方法签名；确认后写代码。

范围（只做这些）：
- 新模块 lx-modules/lx-module-workflow，开关 lx.module.modules.workflow.enabled，默认关闭；
- 依赖 flowable-spring-boot-starter-process 6.8.0（版本放 lx-dependencies），
  flowable 配置按 §13.2：idm 关闭、异步执行器关闭、history-level=audit；
- 迁移 V46 建 wf_category / wf_process_def（db/migration/workflow/），
  V47 建菜单 6000 段与 platform:workflow:* 权限（幂等，写法同其它模块）；
- 内置示例 BPMN demo_leave.bpmn20.xml（两级审批，${approver} / ${approver2}），
  模块启用且未部署时自动部署一次；
- 接口按 §13.3；页面按 §13.4（流程定义 / 我的待办 / 我发起的 / 我的已办）；
- 驳回即终止；撤回仅发起人且下一节点未办理；停用流程不可发起。

硬约束：
- 业务代码只依赖 WorkflowEngine 接口，不直接注入 RuntimeService / TaskService；
- 不建 wf_form* / wf_business / wf_cc，不改 CMS 与会员模块；
- 不改历史迁移；菜单与权限 SQL 幂等；文案中英双份；
- 关闭模块时 Bean 不装配、接口 404、菜单不下发、Flyway 跳过 workflow 目录。

交付：代码 + 单测（状态机 / 权限，预计 +8~10 项）+ Flyway 实跑 +
.local/workflow-check.mjs（导入 / 发起 / 同意 / 驳回 / 撤回 / 越权 / 关闭态）+
后台 npm run build + 浏览器走查 + 文档（docs/08 落地小节、docs/13 §12 追加、
docs/21 追加、README 功能与接口）。完成后 git commit（不 push，除非明确要求），
列出验收结果与遗留。
```

### 13.8 落地记录（2026-11-28，已完成）

与上一节方案的差异，都是踩出来才改的：

| 方案 | 实际 | 原因 |
|---|---|---|
| `flowable-spring-boot-starter-process` | `flowable-spring` + 自建 `ProcessEngineFactoryBean` | starter 的自动装配在模块关闭时照样启动引擎并建 `ACT_*`，违背“关闭零副作用”；自建才能整个配置挂在 `lx.module.modules.workflow.enabled` 上 |
| 未提 liquibase | `spring.liquibase.enabled=false` | `flowable-spring` 把 `liquibase-core` 带进 classpath，Boot 会自动装配并找 `db/changelog/db.changelog-master.yaml`，直接启动失败；本项目迁移只走 Flyway |
| “Bean 随开关装配” | 引擎、`FlowableWorkflowEngine`、两个 Service、三个 Controller 全部加 `@ConditionalOnProperty` | 只给 Config 加条件不够：关闭态下适配器仍要注入 `ProcessEngine`，启动即失败 |

实测结果：

```text
mvn -o test                     346 项 / 58 类，0 失败（新增 6 项，2 个测试类）
Flyway                          开发库 V45 → V47；V46 建 wf_category / wf_process_def，V47 建 12 条菜单
ACT_* 表                        30 张；未建 ACT_ID_*（disableIdmEngine）与 ACT_EVT_*（disableEventRegistry）
内置示例                        demo_leave 两级审批，首次启用自动部署 v1，重启不重复部署
workflow-check.mjs              23/23（发起 / 待办 / 同意 / 驳回 / 撤回 / 越权 / 停用 / 搜索）
关闭态（全新库）                 接口 404、菜单 0 条、无 ACT_*/wf_* 表、Flyway 最高 V45
后台构建                        vite build 通过
```

**已知限制**（都在方案里声明过，这里收紧口径）：

- 没有在线设计器：只认上传 BPMN；改流程要重新部署，即新版本，旧实例按启动时版本跑完。
- 没有表单：标题 / 说明 / 审批人由页面收集；业务字段接入要等 `wf_business` 那一刀。
- 驳回即终止，不退回上一节点；撤回要求“没有任何节点办理过”。
- 审批人是写死在 `${approver}` / `${approver2}` 变量里的具体用户，没有角色 / 部门 / 上级解析。
- 前端只做了 `vite build` 与接口级验收，**没有做浏览器点击走查**（本环境无浏览器工具）；
  页面交互（上传、弹窗、抽屉）需人工过一遍。
---

## 14. 第二刀方案：动态表单、会签与条件、CMS 审核接入（2026-11-28 草拟，待确认）

第一刀把「发起 → 待办 → 同意 / 驳回 → 完结」跑通了，但只能填标题、说明和两个审批人。
第二刀要解决“真能拿来办事”的三件事：**表单**、**多人审批与分支**、**业务单据接入**。

### 14.1 切片：拆成三刀，每刀独立可验收

| 刀 | 内容 | 依赖 | 验收标志 |
|---|---|---|---|
| B1 动态表单 | 表单定义 / 版本 / 渲染 / 服务端校验 / 与流程绑定 / 实例快照 | 无 | 发起一个“金额 + 事由 + 附件说明”的流程，必填和范围在后端也拦得住 |
| B2 会签与条件 | 会签（比例通过）、或签（首人通过）、条件分支 | B1（字段即变量） | 同一个流程 3 人会签半数通过；金额 > 5000 走总经理节点 |
| B3 CMS 审核接入 | `wf_business` 绑定、业务回调 SPI、文章“提交审核” | B1 + B2 | 文章提交审核 → 门户不可见 → 同意后上线 / 驳回回草稿 |

**为什么这么切**：B2 的会签人、条件变量都来自表单字段，没有 B1 就只能写死；
B3 的文章审核单需要表单承载“审核意见 + 期望发布时间”，且回调要判重（`wf_business`），
放在最后能复用前两刀的产物，也避免一刀改三个模块。

### 14.2 B1：动态表单

**数据模型（`V48__workflow_form.sql`，`db/migration/workflow/`）**

| 表 | 说明 |
|---|---|
| `wf_form` | 表单定义：`form_key`（唯一）/ `name` / `schema_json` / `version`（已发布版本，0=未发布）/ `status` |
| `wf_form_version` | 发布快照：`(form_id, version)` 唯一，内容只增不改，历史实例按旧版本渲染 |
| `wf_instance_form` | 实例表单快照：`process_instance_id` 唯一 + `form_key` + `form_version` + `data_json` |

- `wf_process_def` 加一列 `form_key`（`ALTER TABLE`，可空）：部署时在导入弹窗里选“绑定表单”。
- 字段不拆表：`schema_json` 就是唯一真源，后台不做按字段的 SQL 查询，拆 `wf_form_field` 只会增加同步成本。

**Schema 契约（只做这些类型）**

```json
{
  "fields": [
    { "key": "amount",   "label": "金额", "type": "number",   "required": true, "min": 0, "max": 100000, "precision": 2 },
    { "key": "reason",   "label": "事由", "type": "textarea", "required": true, "maxLength": 500 },
    { "key": "expectAt", "label": "期望时间", "type": "date" },
    { "key": "urgent",   "label": "是否加急", "type": "switch" },
    { "key": "approvers","label": "会签人", "type": "user", "multiple": true, "required": true }
  ]
}
```

- 类型固定 9 种：`input / textarea / number / select / radio / date / datetime / switch / user`；
  `select / radio` 带 `options:[{label,value}]`。
- **不做**联动规则（`rules`）、字段权限矩阵、附件上传：联动一上就要表达式求值器，收益在第三刀才出现。
- 字段 `key` 直接作为流程变量名——这是 B2 条件分支能工作的前提，文档和页面都写清楚。

**校验**

- 前端按 schema 生成 Element Plus 表单（`required / maxLength / min / max / pattern`），
  统一组件 `WorkflowFormRenderer.vue`，发起页与办理详情共用。
- 后端 `WfFormValidator` 用同一份 schema 再校验一次（必填、类型、范围、选项归属），**以后端为准**。
- `user` 字段只校验非空与数量，不校验“用户是否存在”（工作流模块不依赖 system，边界干净）。

**绑定与发起**

- 导入 BPMN 时选表单；`wf_process_def.form_key` 为空表示无表单（第一刀的 demo_leave 也顺手绑一个示例表单）。
- `GET /api/admin/workflow/instance/form?processKey=x` 返回 `{schema, formKey, formVersion}`。
- `POST /instance/start` 请求体改为 `{processKey, title, remark, formData:{...}}`；
  后端按 schema 校验 → 落 `wf_instance_form` 快照 → 校验值写进流程变量 → 启动实例（一个事务）。

**接口与页面**

| 接口 | 说明 |
|---|---|
| `GET /form/list` `GET /form/{id}` | 表单列表 / 详情（含草稿 schema） |
| `POST /form` `PUT /form/{id}` | 新建 / 编辑草稿（已发布不可改，改就是新版本） |
| `POST /form/{id}/publish` | 发布：`version+1`，写快照，`wf_form.version` 指向最新 |
| `DELETE /form/{id}` | 没有任何流程定义引用、没有实例快照时允许删 |

- 页面：工作流 → 表单管理（列表 + 抽屉编辑器：字段增删、类型、必填、长度 / 范围、选项、上下移动；右侧实时预览）。
  **不做拖拽画布**，也不引 `form-create`：多一个重型依赖，只为省“加号点两下”的功夫，不划算。
- 发起弹窗：选流程 → 拉 schema → 渲染 → 校验 → 提交；待办详情抽屉里只读展示表单值。

### 14.3 B2：会签、或签、条件分支

**变量约定（关键）**

- 表单字段 `key` 原样进流程变量；`user` 多选字段写 `List<String>`（用户 ID），单选写 `String`。
- 会签人字段固定叫 `approvers`（user 多选）；通过比例字段叫 `approvePercent`（0~100，默认 50）。
  用百分比而不是 0~1 的小数：JUEL 的整数除法会退化成 Double，和 BigDecimal 比较容易踩坑，
  完成条件写成乘法 `${nrOfCompletedInstances * 100 >= nrOfInstances * approvePercent}`。
- 审批人姓名用 `assigneeNames` 映射（第一刀已有），会签时把多人的名字一起写进去。

**示例流程（随模块资源打包，启用时未部署则自动部署）**

| key | 名称 | 形态 | 关键片段 |
|---|---|---|---|
| `demo_leave` | 示例：两级审批 | 串行（第一刀保留） | `assignee="${approver}"` / `"${approver2}"` |
| `demo_countersign` | 示例：三人会签 | 多人，比例通过 | `collection="${approvers}" elementVariable="approver"`，`completionCondition="${nrOfCompletedInstances/nrOfInstances >= approveRatio}"` |
| `demo_orsign` | 示例：或签 | 多人，首人通过 | 同上，`completionCondition="${nrOfCompletedInstances >= 1}"` |
| `demo_amount` | 示例：金额分支 | 排他网关 | `${amount > 5000}` → 总经理；默认 → 主管 |

- 或签里一旦有人同意，其余任务由引擎自动删除；有人驳回仍然整单终止（与第一刀语义一致）。
- 条件分支不做可视化规则编辑器：表达式写在 BPMN 里，变量名必须和表单字段对齐。
  **部署时不校验变量名**（做不到可靠静态校验），运行到网关未命中会报错——这条写进页面提示。

**代码改动**

- `StartProcessRequest` 去掉 `approver / approver2 / approverName / approver2Name`，统一走 `formData`；
  审批人由表单的 `user` 字段提供。第一刀未上线，这里直接切，不保留兼容分支。
- `WorkflowEngine.start` 的变量装配从“固定三个”改成“表单校验后的键值对 + 系统键（title / remark / initiator / assigneeNames）”。
- 任务列表的“待办”天然按 assignee 查，会签下每个人各有一条，无需改查询。

### 14.4 B3：CMS 审核接入

**绑定表（`V49__workflow_business.sql`）**

```sql
CREATE TABLE wf_business (
  id                  bigint      NOT NULL,
  business_type       varchar(64) NOT NULL,   -- cms_article
  business_id         bigint      NOT NULL,
  process_instance_id varchar(64) DEFAULT NULL,
  status              varchar(20) NOT NULL,   -- running / approved / rejected / canceled
  create_by / create_time / update_time,
  PRIMARY KEY (id),
  UNIQUE KEY uk_business (business_type, business_id),
  KEY idx_instance (process_instance_id)
);
```

**回调 SPI（工作流模块定义，业务模块实现）**

```java
public interface WorkflowBusinessHandler {
    String businessType();                                  // cms_article
    String titleOf(String businessId);                       // 待办里显示的标题
    void onStarted(String businessId, String processInstanceId);
    void onFinished(String businessId, String result, String comment);  // approved / rejected
    void onCanceled(String businessId, String reason);
}
```

- 工作流模块只依赖接口；CMS 模块加 `lx-module-workflow` 的 `optional` 依赖实现 `CmsArticleAuditHandler`。
- 工作流关闭时 CMS 的 Handler 照常装配但不被调用；`submit-audit` 接口先判开关，直接报“工作流模块未启用”。

**CMS 侧改动**

- 文章状态加 `4 = 审核中`（`char(1)` 不用改表结构）；门户所有查询只认 `1`，审核中天然不可见，**门户不用改**。
- `cms_article` 加 `audit_comment varchar(500)` 与 `audit_time datetime(3)`（`V50__cms_article_audit.sql`）：
  驳回原因要能回看，不能塞 `remark` 覆盖运营备注。
- 新接口 `POST /api/admin/cms/article/{id}/submit-audit`（权限 `platform:cms:article:submit-audit`）：
  仅 `0 草稿` / `2 已下线` 可提交 → 置 `4` → 启动 `cms_article_audit` 流程（`businessKey = cms_article:{id}`）→ 写 `wf_business`。
- 审核通过：`onFinished(approved)` → `status=1`、写 `publishTime`（沿用 `CmsArticleService.publish` 的快照逻辑）；
  驳回：`status=0`、`audit_comment=意见`、`audit_time=now`；撤回：`status=0`。
- 后台文章列表加「提交审核」按钮与「审核中」标签；待办列表的标题从 `wf_business → Handler.titleOf` 取。

**事务与幂等**

- 提交审核、办理任务都在同一个事务里（Flowable 与业务共用 `PlatformTransactionManager`）：
  回调抛异常 → 任务不完成、文章状态不变，不会出现“流程通过但内容没上线”。
- `wf_business.status` 已终态则跳过回调（重复回调 / 重试都安全）；不做 MQ、不做重试队列。

### 14.5 编号与权限占用

| 对象 | 占用 |
|---|---|
| Flyway | V48 表单 / V49 业务绑定 / V50 CMS 审核字段与字典 |
| 菜单 | 6050 表单管理（+ 6051~6055 按钮）、CMS 侧复用 3010 文章 + 新按钮权限 |
| 权限码 | `platform:workflow:form:list|add|edit|publish|remove`、`platform:cms:article:submit-audit` |
| 字典 | `cms_article_status` 增加 `4 = 审核中` |

### 14.6 验收（按刀）

```text
B1  mvn test 新增校验器 / 版本 / 快照用例（约 +10）
    表单发布 version+1、改已发布表单被拒、必填与范围服务端拒绝、实例快照不随表单改版变化
B2  会签 3 人：2 人同意后完成；或签：1 人同意后其余任务消失；金额 6000 走总经理、3000 走主管
    会签中一人驳回：整单 rejected，其余任务清理
B3  文章提交审核 → 门户列表 / 详情 404 或不可见 → 同意后可见、publishTime 正确
    驳回 → 回草稿 + audit_comment 落库；撤回 → 回草稿
    重复回调不重复发布（wf_business 终态判重）
    工作流关闭：submit-audit 报“模块未启用”，菜单不下发
关闭态  全新库跑到 V47，无 wf_form / wf_business，ACT_* 不建
```

### 14.7 风险

| 风险 | 对策 |
|---|---|
| 表单字段名与 BPMN 表达式不一致，运行到网关才炸 | 导入页展示变量清单；示例流程给出对照；错误信息带上变量名 |
| 会签完成条件表达式写错（`nrOfCompletedInstances` 拼错） | 部署时引擎会做表达式语法校验；示例流程作为对照，文档贴出片段 |
| CMS 状态 `4` 漏处理（回收站 / 定时发布 / 版本 / 统计） | V50 里把字典补上；逐个检查 `status` 分支，写进验收清单 |
| 回调与任务同事务，CMS 抛异常导致审批办不掉 | 回调内只做状态更新与快照，不做外部 IO；异常向上抛，让审批人重试 |
| `user` 字段不校验用户存在，可能选到已停用账号 | 前端只列启用用户；后端不查（边界），停用账号的待办仍可见，属可接受 |

### 14.8 需要你确认的 5 件事

1. **表单编辑器形态**：字段列表 + 抽屉（推荐）／纯 JSON 文本／拖拽画布（要引 `form-create`）。
2. **是否直接切掉第一刀的 `approver/approver2` 入参**：推荐切（未上线，不留兼容分支）。
3. **CMS 审核中状态**：新增 `4`（推荐）／复用草稿 + 标记字段。
4. **会签默认通过比例**：0.5（推荐，页面可改）／全票。
5. **驳回是否退回上一节点**：仍不做（推荐，维持“驳回即终止”）。

### 14.9 B1 开工提示词（确认后使用）

```text
在 E:\java\lingxiao 实现工作流第二刀的 B1：动态表单。
先读 docs/08-workflow.md §5、§14（方案与验收）、docs/06-modularity.md、AGENTS.md，
基线在 1a08835 之后、工作区干净，mvn -o test 应为 346 项 / 58 类。

范围：V48 建 wf_form / wf_form_version / wf_instance_form，wf_process_def 加 form_key；
表单 CRUD + 发布（版本快照）；schema 9 种字段；WfFormValidator 服务端校验；
发起改为 formData 并落实例快照；后台「表单管理」页面与发起弹窗渲染；
示例表单绑定到 demo_leave。不做联动规则、字段权限矩阵、附件上传、拖拽画布。

硬约束：不引新前端依赖；表单字段 key 即流程变量名；已发布表单不可改；
发起与校验同一事务；迁移用 INSERT ... SELECT ... WHERE NOT EXISTS，不写 LIMIT；
文案中英双份；单测覆盖校验器与版本快照。
交付：代码 + 单测 + .local/wf-form-check.mjs + 后台构建 + 文档，commit 不 push。
```

### 14.10 B1 落地记录（2026-11-28，已完成）

与 §14.2 的差异，都是实现时才定下来的：

| 方案 | 实际 | 原因 |
|---|---|---|
| `wf_form` 带 `status` 列 | 去掉，用 `version` 判断：0=从未发布 | 两列表达同一件事，容易不一致；发布即生成快照，`version>0` 就是“有线上版本” |
| 发起时存原始 `formData` | 存**校验归一后**的值 | 抽屉里要显示去掉首尾空格、类型正确的值，否则同一份数据两处显示不一致 |
| 服务里取当前登录人 | `operatorId` 由 Controller 传入 | 单测在无 Web 上下文时 `LoginUtil` 抛 `InvalidContextException`；服务层不该依赖 Sa-Token |
| 改已发布表单 = 新版本 | 编辑改草稿、发布才生成快照；表单标识发布后不可改 | 与 CMS 内容的“草稿 / 发布”模型一致，运营不会误改线上 |
| 示例流程绑定表单 | `ensureDemoForm` 先建表单并发布 v1，`ensureDemoProcess` 再部署流程并写 `form_key`；老库启动时补一次 `form_key` | 从第一刀升级上来不能要求用户手动重导入 |

**实测**

```text
mvn -o test          357 项 / 60 类，0 失败（新增 11 项：校验器 6、表单服务 4、发起改造后 3 - 旧 2）
Flyway               V47 → V48；wf_form / wf_form_version / wf_instance_form + wf_process_def.form_key
示例表单             demo_leave_form v1，四字段：approver / approver2 / days / reason
wf-form-check.mjs    23/23（列表 / 详情 / 按流程取表单 / 必填与范围拒绝 / 发起 / 快照 / 版本 / 删除保护 / 定义校验）
workflow-check.mjs   23/23（第一刀回归，入参已改为 formData）
关闭态（wfoff 库）   表单接口 404、无 wf_form 三表、菜单 0 条
后台构建             vite build 通过；check-i18n-keys missing=none（1677 键）
```

**已知限制**

- 没有联动规则与字段权限矩阵；审批节点表单只读，不能“审批人补填字段”。
- `user` 字段只校验非空，不校验用户是否存在 / 是否停用（工作流不依赖 system 模块）。
- 附件字段没做。
- 前端仍只到构建层，未做浏览器点击走查。

### 14.11 B2 落地记录（2026-11-28，已完成）

与 §14.3 的差异与实测：

| 方案 | 实际 | 原因 |
|---|---|---|
| 比例字段 `approveRatio`（0~1） | `approvePercent`（0~100） | JUEL 的 `/` 在整数上会退化成 Double，再和 BigDecimal 比较容易出错；改成两边都乘 100 只做整数比较 |
| 示例流程逐个手写部署 | `DEMOS` 静态列表 + 循环部署，缺哪个补哪个，老库只补 `form_key` | 4 个示例要能独立升级，不能互相牵连 |
| 时间线里“没办的任务” | 区分“正常办理完成”和“被删除”：按任务 / 实例的 `deleteReason` 判驳回、撤回、未办理 | 会签达标后剩余任务被引擎删除，`endTime` 也有值，只看 `endTime` 会显示成“同意” |

**四个示例（都随模块打包，启用时缺则部署）**

| key | 形态 | 表单字段 |
|---|---|---|
| `demo_leave` | 串行两级 | approver / approver2 / days / reason |
| `demo_countersign` | 会签，按比例通过 | approvers（多选）/ approvePercent / reason |
| `demo_orsign` | 或签，首人通过 | approvers（多选）/ reason |
| `demo_amount` | 排他网关 | amount / approver（主管）/ boss（总经理）/ reason |

**实测**

```text
wf-sign-check.mjs    28/28：会签 3 人 2 人通过即完成、剩余任务清空、时间线含“未办理”；
                     会签驳回整单终止且其余任务清理；或签首人通过即完成；
                     金额 6000 走总经理、3000 走主管；会签已办一人后不能撤回
wf-form-check.mjs    23/23（B1 回归）
workflow-check.mjs   23/23（第一刀回归）
mvn -o test          357 项 / 60 类，0 失败（B2 是引擎行为，没有新增单测，靠上面三套集成脚本兜）
vite build           通过；check-i18n-keys 1678 键 missing=none
```

**已知限制**

- 没有可视化条件编辑器，表达式里的变量名要和表单字段 key 手工对齐。
- 会签没有“逐人会签意见汇总”视图，时间线按任务逐条列。
- 驳回仍是整单终止，不支持“退回上一节点”。
- 前端未做浏览器点击走查。

### 14.12 B3 落地记录（2026-11-28，已完成）

与 §14.4 的差异与实测：

| 方案 | 实际 | 原因 |
|---|---|---|
| 回调由工作流直接调业务 | 工作流只出 `WorkflowBusinessHandler` 接口，CMS 实现 `CmsArticleAuditHandler`，按 `businessType` 匹配 | 工作流模块反过来依赖 CMS 就成环了；现在只有 CMS 单向依赖工作流，且用 `optional` 不向下传递 |
| 回调时机“流程结束” | `WfRuntimeService` 在 complete / reject / withdraw 之后调 `WfBusinessService.afterCompleted`，用 `engine.detail` 判实例状态 | 引擎没有“流程结束事件”可挂（要开事件注册表），同事务里读自己的历史最直接 |
| 提交审核直接改状态 | 先启动流程、再改状态，同一个事务 | 反过来的话启动失败会留下“审核中但没流程”的文章 |
| 审核中能否编辑 | 发布 / 下线 / 排期 / 编辑全部拒绝（`mustNotAuditing`） | 流程与状态各说各话比“不能编辑”更糟 |

**实测**

```text
wf-cms-audit-check.mjs  25/25：
  提交审核 → 状态 4、门户不可见、待办出现在审核人名下
  同意 → 状态 1、publishTime 回写、auditComment 落库、门户可见
  驳回 → 状态 0、auditComment / auditTime 落库
  撤回 → 状态 0，且可再次提交并生成新待办
  已发布文章不能再提交；审核中不能直接发布、不能编辑
关闭态（workflow=false）  submit-audit 返回“工作流模块未启用”，文章仍是草稿；CMS 其它功能正常
wf-sign / wf-form / workflow-check  28 / 23 / 23 全绿
mvn -o test              361 项 / 61 类，0 失败（新增 4 项回调映射测试）
vite build               通过；check-i18n-keys 1686 键 missing=none
```

**已知限制**

- 只有单级审核、指定具体审核人；角色 / 部门 / 多级审核留后续刀。
- 审核意见只保留最近一次；完整意见在流程时间线里。
- 工作流关闭时 CMS 仍可用，只是不能提交审核。
- 前端未做浏览器点击走查。

---

## 15. 第三刀方案：角色/部门审批人、退回上一节点、意见汇总、移动端（2026-11-28 草拟，待确认）

第二刀让工作流能办真事，但审批人只能一个个点、驳回只能整单终止、手机上完全用不了。
第三刀补这四块，仍按“每刀独立可验收”拆。

### 15.1 切片

| 刀 | 内容 | 依赖 | 验收标志 |
|---|---|---|---|
| C1 角色 / 部门审批人 | 任务按角色或部门派发，谁有资格谁办，先认领再办理 | 无 | 一条“部门审批”流程，部门内任意一人认领后办理，其他人看不到已认领任务 |
| C2 退回上一节点 | 串行流程把当前任务退回上一个已办节点，重新填意见 | C1（查询改动顺带） | 二级审批退回一级，一级再同意后重新走到二级 |
| C3 逐人意见汇总 | 详情里按节点分组显示每个人的意见与会签进度 x/y | 无 | 三人会签详情能看到 2/3 已办、每人的意见与时间 |
| C4 移动端 | uni-app 工程，H5 优先：登录 / 待办 / 详情 / 同意 / 退回 / 驳回 | C1~C3 | 手机浏览器完成一次完整审批 |

**为什么这么排**：C1 会改待办查询与任务办理的核心路径，必须单独一刀并回归现有三套脚本；
C2 依赖 C1 顺带修的“任务归属”语义；C3 只读聚合，风险最低；C4 是全新工程，放最后，
避免它拖住后端三项。

### 15.2 C1：角色 / 部门审批人

**引擎侧**

- 任务不设 `assignee`，写 `flowable:candidateGroups="role:5"` 或 `dept:12`；
  Flowable 只把字符串存进 `ACT_RU_IDENTITYLINK`，不需要 `ACT_ID_*`、不需要 GroupService。
- 待办查询从“只看 assignee”改成三段或：
  `assignee = 我` OR `candidateUser = 我` OR `candidateGroup IN (我的角色组、我的部门组)`。
- 办理前先 `claim`：候选人里任何一人认领后任务归属他，其他人不再看到——
  这是引擎语义，不要让所有人同时能办同一条。
- 部门按“整棵子树”解释（复用 `sys_dept_closure`），`dept:12` 表示 12 及其下级部门的人。

**身份桥**

- 工作流模块定义 `WorkflowIdentityProvider`：
  `List<String> candidateGroupsOf(Long userId)`、`List<Long> usersOfGroup(String groupKey)`、`String displayNameOf(Long userId)`。
- 实现放在 `lx-boot`（组合根），读 `sys_user_role` / `sys_dept_closure`——
  工作流模块不依赖 system 模块，system 也不用反过来依赖工作流。
- 桥不存在时（例如单模块集成）退化成“只能按 assignee 派发”，不影响已有流程。

**接口与页面改动**

- 待办列表增加“候选人”来源；行上加“认领”按钮（认领后变为“办理”）。
- 详情里显示“候选人：角色/部门名称”，方便审批人知道为什么是自己的单。
- 发起页不再要求选审批人：`approver` 字段只在“指定人”流程里存在。

**示例流程（随模块打包）**

| key | 名称 | 派发方式 |
|---|---|---|
| `demo_dept_audit` | 示例：部门审批 | `candidateGroups="dept:{deptId}"`，部门 ID 从表单数字字段传入 |
| `demo_role_audit` | 示例：角色审批 | `candidateGroups="role:{roleId}"` |

### 15.3 C2：退回上一节点

**语义先定清楚**

- **退回**：回到上一个已办节点重新审批，流程继续，变量不清空。
- **驳回**：整单终止（第二刀语义），两者并存，按钮分开、文案分开。

**实现**

- 目标节点不靠画流程图推：读 `ACT_HI_TASKINST` 里该实例已完成任务，按 `endTime` 倒序取
  第一个与当前 `taskDefinitionKey` 不同的节点，就是“上一节点”；取不到（当前是第一个节点）直接拒绝。
- 执行用 `runtimeService.createChangeActivityStateBuilder().moveActivityIdTo(当前 activityId, 目标 activityId)`，
  Flowable 6.8 原生支持（已用 javap 确认）。
- 前置校验：
  - 实例必须只有 1 个活动任务（会签 / 并行分支下不提供退回，直接报错）；
  - 操作人必须是当前任务的处理人（认领后）或超管；
  - 目标节点必须是本实例历史里出现过的用户任务。
- 退回时写一条意见到被结束的任务（`ACT_HI_COMMENT`），并在任务上标记 `deleteReason = return:...`，
  时间线显示“退回”，而不是“同意”。
- 退回后上一节点重新生成待办，原审批人重新办理；会签场景不支持退回。

**权限**：`platform:workflow:task:return`（菜单 6060 段按钮）。

### 15.4 C3：逐人意见汇总

- `InstanceDetailVO` 增加 `opinions`：按节点聚合 `{nodeName, definitionKey, total, completed, items[{assigneeName, action, comment, time}]}`。
- 会签进度：`total` 取该节点历史任务总数，`completed` 取已结束且非删除的数量，
  页面显示 `2/3 已办`。
- 时间线保留（按时间看过程），意见汇总按节点看结论——两者互补，不再新增独立页面。
- 只读聚合，无新表；数据全部来自 `ACT_HI_TASKINST` / `ACT_HI_COMMENT`。

### 15.5 C4：移动端

**范围（先做 H5，小程序后置）**

| 做 | 不做 |
|---|---|
| 新建 `lx-ui-mobile`（uni-app + Vue3 + Vant 风格），编译 H5 | 微信小程序发布、App 打包 |
| 登录（后台账号，`lx-platform-token` 放本地存储） | 注册 / 找回密码 / 会员域 |
| 我的待办 / 已办列表、详情（表单只读 + 时间线 + 意见汇总） | 发起流程（第二期再加） |
| 同意 / 退回 / 驳回（带意见） | 附件上传、消息推送 |

- 接口全部复用 `/api/admin/workflow/**`，不新增移动端专用接口；
  Sa-Token 走 header，小程序也能用（不吃 Cookie）。
- 生产走同域 Nginx（`/api` 反代），开发用 vite proxy，避免 CORS 配置分叉。
- 登录态过期统一跳登录页；不做静默续期。

**落地补充（2026-12-01）**

C4 交付后，移动端补齐了「发起 / 我发起的 / 已办」三页：

| 项 | 落地 |
|---|---|
| 发起 | 选启用中的流程 → 动态表单 9 种字段 → 审批人按账号/昵称搜索；提交带 `assigneeNames` |
| 我发起的 | 状态 + 当前节点；运行中可撤回 |
| 已办 | 已办任务与意见，详情只读 |
| 接口 | 新增 `GET /instance/startable`、`GET /identity/users`，门禁都是 `instance:start`；没有为移动端新造业务接口 |
| 导航 | 底部四标签；详情按 `from` 返回原列表 |

原计划里的「发起流程第二期」「已办列表」已由这一刀覆盖；仍未做：附件、消息推送、小程序发布。
细节见 `docs/13` §12.59、`docs/21` §88。

### 15.6 编号与权限

| 对象 | 占用 |
|---|---|
| Flyway | `V51`：只加“退回”按钮与认领按钮权限（无新表） |
| 菜单 | 6060 退回、6061 认领（挂在“我的待办”下） |
| 权限码 | `platform:workflow:task:return`、`platform:workflow:task:claim` |
| 新增模块 | `lx-ui-mobile`（前端工程，不进后端依赖） |

### 15.7 验收

```text
C1  部门审批：dept 内 A 认领后 B 看不到；B 直接办理被拒（未认领且非处理人）
    角色审批：有角色的都能看到；无角色看不到
    回归：第一刀 / B1 / B2 / B3 四套脚本全绿（assignee 流程不受影响）
C2  串行两级：二级退回一级 → 一级重新同意 → 二级重新待办；
    第一节点退回报错；会签流程退回报错；非处理人退回报 403
C3  三人会签：详情 opinions 显示 2/3、逐人意见与时间；串行流程按节点分组
C4  手机浏览器：登录 → 认领 → 同意 → 列表消失；退回与驳回各验一次
单测  身份桥解析（角色 / 部门子树）、退回目标节点推导、会签进度聚合，预计 +8~10
```

### 15.8 风险

| 风险 | 对策 |
|---|---|
| 待办查询改动影响既有流程 | 三种来源用 or 合并，assignee 流程行为不变；四套脚本回归 |
| 认领后长期不办导致流程卡住 | 认领可释放（本期只做本人释放），催办留后续 |
| 退回在会签 / 并行下语义混乱 | 直接拒绝并提示“多人审批不支持退回” |
| 退回到已删除节点 / 变量冲突 | 目标节点必须来自本实例历史；变量不清理，文档写明 |
| 移动端工期不可控 | 单独一刀、只做三页，先 H5；小程序另立需求 |
| 身份桥读 system 表 | 桥放组合根，不引模块反向依赖；桥缺失时退化为 assignee 模式 |

### 15.9 需要你确认的 5 件事

1. **角色/部门派发方式**：引擎候选组 + 认领（推荐）／发起时展开成具体人（简单但人员变动不跟随）。
2. **退回范围**：只支持串行流程、只退上一节点（推荐）／允许选任意历史节点。
3. **退回与驳回并存**：两个按钮两个语义（推荐）。
4. **意见汇总位置**：详情抽屉里按节点分组（推荐）／单独“审批记录”页。
5. **移动端**：uni-app 只做 H5 三页（推荐）／同时做小程序发布。

确认后从 C1 开始，提示词见 §15.10。

### 15.10 C1 开工提示词（确认后使用）

```text
在 E:\java\lingxiao 实现工作流第三刀 C1：角色 / 部门审批人。
先读 docs/08-workflow.md §15（方案与验收）、§13.8 的模块开关约定、AGENTS.md；
基线在 281056a 之后、工作区干净，mvn -o test 应为 361 项 / 61 类。

范围：
- 工作流模块加 SPI WorkflowIdentityProvider（candidateGroupsOf / usersOfGroup / displayNameOf），
  实现在 lx-boot（读 sys_user_role、sys_dept_closure），桥缺失时退化为 assignee 模式；
- 引擎 pageTodo 支持 assignee / candidateUser / candidateGroup 三段或；complete 前 claim；
  SPI 签名改动要同步 WfRuntimeService 与单测；
- V51 只加按钮权限 platform:workflow:task:claim；示例流程 demo_dept_audit / demo_role_audit；
- 后台待办列表显示“候选人”，增加“认领”按钮；详情显示候选人来源；
- 不改 B1 表单、B2 会签、B3 CMS 审核的逻辑。

硬约束：不引新后端依赖；工作流模块不依赖 system 模块；关闭模块时接口 404、不建表；
文案中英双份；迁移幂等（INSERT ... SELECT ... WHERE NOT EXISTS，不写 LIMIT）。

交付：代码 + 单测（身份桥 / 候选查询 / 认领校验，预计 +6~8）+ .local/wf-candidate-check.mjs +
四套既有脚本回归 + 后台构建 + 文档，commit 不 push。
```

### 15.11 C1 落地记录（2026-11-28，已完成）

与 §15.2 的差异：

| 方案 | 实际 | 原因 |
|---|---|---|
| 两个示例流程（部门 / 角色各一个） | 一个 `demo_candidate`，候选组由表单字段 `candidateGroup` 传入（`role:1` / `dept:1`） | 一套 BPMN 覆盖两种派发，验收也少维护一份资源；字段用 `pattern` 限制格式，填错在表单校验就被拦 |
| 待办只显示“候选人” | 候选人 = 角色组 + 部门**全部祖先**（`sys_dept_closure.selectAncestors`） | 任务写 `dept:12` 时，12 的下级部门的人都应能看到 |
| 办理要求“先认领” | 办理时自动认领；显式「认领」按钮用于“我先占住” | 少一步操作，但引擎语义不变：认领后其他人看不到 |
| 详情显示候选人 | 待办列表显示候选组可读名称（角色「超管」/ 部门「凌霄科技」），详情暂不展示 | 详情多加一块不值，列表已经能看出为什么是自己的单 |

**SPI 变更**：`pageTodo` / `complete` / `reject` 增加 `groupKeys`；新增 `claim`。`groupKeys` 由
`WorkflowIdentityProvider` 提供，引擎不查组织数据。

**实测**

```text
wf-candidate-check.mjs  19/19：部门候选可见且未认领、候选组有名称、认领后归属本人并办理、
                              角色候选可见、未认领直接办理自动认领、未知部门不进我的待办、
                              非法组格式被表单规则拒绝
回归                    workflow 23 / form 23 / sign 28 / cms-audit 25，全绿
mvn -o test             367 项 / 62 类（新增身份桥 4 项、运行层 2 项）
vite build              通过；check-i18n-keys 1691 键 missing=none
```

**已知限制**

- 认领后不能释放（后续可加“释放”按钮）。
- 候选组名称只支持 role / dept 两种前缀。
- 部门候选按“祖先链”匹配，跨部门兼任需要用户在多部门里，本期只有单部门字段。
- 前端未做浏览器点击走查。

### 15.12 C2 落地记录（2026-11-28，已完成）

与 §15.3 的差异与实测：

| 方案 | 实际 | 原因 |
|---|---|---|
| 退回到“上一已办节点” | 从 `ACT_HI_TASKINST` 按 `endTime` 倒序取第一个与当前节点不同的 `TASK_DEF_KEY_` | 不依赖 BPMN 图，退回过的流程也能正确回指 |
| 时间线显示“退回” | 识别 Flowable 变更状态时写入的删除原因前缀 `Change activity to ...` | 引擎不给业务级原因，只能按它自己的文案前缀判；已实测该字段就是 `Change activity to firstApprove` |
| 退回意见 | 变更状态前 `addComment` 到被结束的任务，意见随历史保留 | 事后任务已被删除，先写才能留住意见 |

**实测**

```text
wf-return-check.mjs  18/18：
  二级退回一级 → 一级重新有待办、实例仍 running、时间线出现「退回」且意见保留
  一级重新同意 → 再次进入二级 → 同意完成
  第一节点退回报「已经是第一个节点」且流程不变
  会签（2 个活动任务）退回报「不支持退回」，任务未被破坏
  驳回对照仍整单终止
回归                 workflow 23 / form 23 / sign 28 / cms-audit 25 / candidate 19，全绿
mvn -o test          367 项 / 62 类（C2 是引擎行为，没有新增单测，由 18 条集成断言覆盖）
vite build           通过；check-i18n-keys 1694 键 missing=none
```

**已知限制**

- 只支持串行；会签 / 并行 / 子流程直接拒绝。
- 只能退一格，不能选择任意历史节点。
- 退回不清理变量：上一节点重新审批时看到的是最新变量。
- 退回后原审批人可能已无权限（角色/部门候选任务），此时任务回到候选池等人认领。

### 15.13 C3 落地记录（2026-11-28，已完成）

与 §15.4 的差异：

| 方案 | 实际 | 原因 |
|---|---|---|
| 引擎里直接拼 opinions | 抽出纯函数 `OpinionAssembler.assemble(timeline)` | 聚合逻辑能单测，不必起引擎；`TimelineVO` 只多一个 `taskDefinitionKey` |
| “已办数”含驳回/退回 | 只数“同意” | 否则会签 x/y 会被驳回与退回虚高；页面上 `2/3` 必须是真通过数 |
| 单独“审批记录”页 | 详情抽屉里一段「意见汇总」，时间线保留 | 一个看结论、一个看过程，不用来回跳页 |

**实测**

```text
wf-opinion-check.mjs  15/15：
  三人会签 2 人同意 → 汇总 2/3、三条逐人记录、两条意见、未办理的人也在列
  串行：一级 1/1、二级 0/1 且待办理，意见保留
  退回：二级节点出现「退回」+ 意见，一级重新出现待办理，已办数不被虚增
回归                  workflow 23 / form 23 / sign 28 / cms-audit 25 / candidate 19 / return 18
mvn -o test           370 项 / 63 类（新增聚合器 3 项）
vite build            通过；check-i18n-keys 1695 键 missing=none
```

**已知限制**

- 汇总按 `taskDefinitionKey` 分组，同一节点多轮（退回重审）会合并成一组，用 total 体现轮次。
- 没有导出、没有按人筛选。
- 前端未做浏览器点击走查。

### 15.14 C4 落地记录（2026-11-28，已完成）

与 §15.5 的最大差异是**技术栈**：

| 方案 | 实际 | 原因 |
|---|---|---|
| uni-app + Vue3 | Vue3 + Vite + vue-router（hash），无 UI 框架 | 本机 `npm` 是 WSL 存根（`npm -v` 直接弹 WSL 安装提示），装不了 uni-app CLI 依赖；先用同版本 Vue3 把三页做出来 |
| 独立登录页 + 待办 + 详情 | 一致 | 登录、待办、详情与审批三页；发起 / 已办 / 附件 / 推送都不做 |
| 小程序发布 | 不做 | 与方案一致 |

**正因为要留后路，接口层没有绑框架**：`src/api.js` 只用 `fetch`，登录态是
localStorage 里的 `lx-platform-token` + 请求头，1002 自动回登录页；换成 uni-app 或小程序时
只改视图层和构建配置。路由用 hash + `base: './'`，静态托管到任意子目录都不需要 rewrite。

**验证方式（本环境没有浏览器自动化）**

```text
vite build                     通过，dist/index.html 507B + assets 正常产出
静态托管                       index 200、assets 200，产物里能搜到页面文案与 /api/admin/workflow/task/todo
wf-mobile-flow-check.mjs       11/11：按页面真实调用顺序走一遍
                              登录 → auth/info → 待办列表（含候选信息）→ 详情 + 表单快照
                              → 认领 → 同意 → 实例完成 → 待办消失 → 无 token 返回 1002
```

**构建说明**：沙箱里用 `lx-ui-admin/node_modules` 的临时 junction 完成构建（同版本
vue 3.5.45 / vite 5.4.21），验证完已把链接移开，避免 `npm install` 写穿到 admin 的依赖目录。
README 里写了正常开发用的 `npm install` 流程。

**已知限制**

- 只做 H5，没有小程序、没有发起流程、没有已办列表、没有消息推送。
- 没有做真机或浏览器点击走查：这一层的证据是“构建成功 + 产物可托管 + 页面调用序列跑通”。
- 单会话策略沿用后端：手机上重新登录会踢掉同账号的桌面 Token。

---

## 16. 第四刀方案：消息通知、催办、委托代理（2026-11-28 草拟，待确认）

前三刀解决了“能办”，第四刀解决“办的人知道、能催、能请假交接”。
后台目前**没有**面向平台用户的站内信：`sys_notice` 是公告（全员可见的富文本），
`mem_message` 是会员域的，都不能直接拿来用。

### 16.1 切片

| 刀 | 内容 | 验收标志 |
|---|---|---|
| D1 站内信 | `wf_message` + 后台铃铛 + 事件通知（任务到达 / 退回 / 驳回 / 完成） | 发起一单，审批人铃铛出现未读；办理后发起人收到结果通知 |
| D2 催办 | 发起人催当前办理人，限频 | 催办后对方收到消息；30 分钟内重复催办被拒 |
| D3 委托代理 | `wf_delegate` + 代理人代为办理并留痕 | 委托人请假期间，代理人能在待办里看到并办理，时间线记为“代某某办理” |

### 16.2 D1：站内信

**表（`V53__workflow_message.sql`）**

| 字段 | 说明 |
|---|---|
| `msg_id` / `user_id` | 收件人（平台用户） |
| `msg_type` | `task`（任务到达）/ `result`（结果）/ `return`（退回）/ `urge`（催办） |
| `title` / `content` | 列表展示用，标题带流程名 |
| `biz_type` / `biz_id` | `instance` / `task`，点击可跳转 |
| `read_flag` / `read_time` | 未读 / 已读 |
| 审计四字段 + `del_flag` | 与其它业务表一致 |

**触发点（都在办理的同一事务里）**

| 事件 | 收件人 | 说明 |
|---|---|---|
| 发起 / 同意后产生新任务 | 新任务的 `assignee` | **候选组任务不发**：一个部门几十号人群发是噪音，候选任务靠待办列表 |
| 退回 | 发起人 | “你的单被退回，需重新审批” |
| 驳回 | 发起人 | 附最后一条意见 |
| 完成 | 发起人 | “已通过” |

**接口与页面**

| 接口 | 说明 |
|---|---|
| `GET /workflow/message/list` | 当前用户的消息（分页，可选只看未读） |
| `GET /workflow/message/unread-count` | 铃铛红点 |
| `POST /workflow/message/{id}/read`、`/read-all` | 已读 |

- 页面：`Navbar` 加铃铛 + 未读红点，点开右侧抽屉列出消息，点击跳待办 / 详情。
- 权限：按当前登录人过滤，不加权限码（任何登录用户都能看自己的消息）。

### 16.3 D2：催办

- **谁能催**：流程发起人，且实例在跑。
- **催谁**：当前活动任务的办理人；任务未认领（候选）时**拒绝**并提示“任务待认领，催办无意义”。
- **限频**：同一实例 30 分钟一次（常量，不做成参数；真要做成参数时再加 `sys_config`）。
- **留痕**：写一条 `wf_message`（type=`urge`）+ 任务上 `addComment`，时间线能看到“催办”。
- 接口：`POST /api/admin/workflow/instance/{id}/urge`，权限 `platform:workflow:instance:urge`（菜单 6062）。
- 页面：我发起的行上「催办」按钮，仅 running 显示。

### 16.4 D3：委托代理

**表（同 V53）**

| 字段 | 说明 |
|---|---|
| `delegator_id` / `delegate_id` | 委托人 / 代理人 |
| `start_time` / `end_time` | 生效区间（精确到分钟） |
| `process_key` | 可空；空=全部流程，非空=只代理该流程 |
| `status` | 0 启用 / 1 停用 |

**生效与办理**

- 待办查询：代理人除了自己的任务，再查“委托人 = 我的委托规则里那些人的任务”，标记 `delegatedFrom`。
  委托人任务本身仍是他的；两个人都能在待办里看到——委托不是“踢走”，是“多一个人能办”。
- 办理：校验代理规则生效 → `taskService.setAssignee(taskId, 代理人)` → 完成，
  意见自动前缀「（代 张三 办理）」，历史归属清晰。
- **候选任务不适用委托**：任务还没有 assignee，没有“代谁”可言；文档与页面都要写明。
- 同一委托人同一时段只允许一条启用规则（保存时校验），避免“到底按哪条”的歧义。

**接口与页面**

| 接口 | 说明 |
|---|---|
| `GET /workflow/delegate/list` | 我设的委托 + 我作为代理人的委托 |
| `POST /delegate` `PUT /{id}` `PUT /{id}/status` `DELETE /{id}` | CRUD（只能动自己的规则） |
| 页面 | 工作流 → 委托设置（列表 + 弹窗：代理人、时间区间、流程范围） |

### 16.5 编号与权限

| 对象 | 占用 |
|---|---|
| Flyway | `V53`：`wf_message` / `wf_delegate` + 催办按钮 + 委托页菜单 |
| 菜单 | 6062 催办（我的待办/我发起的按钮）、6070 委托设置 + 6071~6074 按钮 |
| 权限码 | `platform:workflow:instance:urge`、`platform:workflow:delegate:list|add|edit|remove` |

### 16.6 验收

```text
D1  发起 demo_leave → 一级审批人未读 +1、消息标题含流程名 → 办理后未读清零
    完成 → 发起人收到 result 消息；退回 → 发起人收到 return 消息
    候选任务（demo_candidate）不发消息（组内无人收到）
D2  发起人催办 → 办理人收到 urge 消息、时间线出现“催办”；30 分钟内再催被拒
    未认领的候选任务催办被拒；非发起人催办被拒
D3  委托人设今天 0:00~23:59 代理给 B → B 待办出现该单（标注代 A）→ B 办理
    时间线 assignee 为 B、意见带“代 A 办理”；区间外 B 看不到；委托人仍可见
    候选任务不出现在代理人待办；同一时段重复规则保存被拒
关闭态  workflow=false 时消息接口 404、不建 wf_message / wf_delegate
单测  事件到消息的映射、催办限频、代理生效判定，预计 +8~10
```

### 16.7 风险

| 风险 | 对策 |
|---|---|
| 通知噪音 | 候选组任务不发；同实例同人短时间合并？不做，本期只做事件级 |
| 消息表膨胀 | 只存标题 + 短内容，不做全文；后续加归档任务（`sys.log.keepDays` 同款） |
| 催办被滥用 | 30 分钟限频 + 只有发起人可催 |
| 委托越权 | 只能代“委托人明确授权”的任务；候选人任务不参与；代理关系每次办理都重校验 |
| 代理人办理后委托人不知情 | 消息同时发委托人（“B 代你办理了…”），本期只做结果消息，够用 |

### 16.8 需要你确认的 6 件事

1. **站内信范围**：工作流专用 `wf_message`（推荐，边界清晰）／做成平台级 `sys_message`（影响 system 模块与所有模块）。
2. **候选组任务不发通知**（推荐）／组内全员群发。
3. **催办限频 30 分钟/实例**（推荐）／不做限频。
4. **委托办理改写 assignee + 意见前缀留痕**（推荐）／用引擎 `delegateTask` 双重确认（更严格但要两次操作）。
5. **委托可限定流程**（推荐，字段可空）／只能全流程代理。
6. **本期只做站内信，不上邮件/短信**（推荐；没有平台级 SMTP/短信配置，硬上要连带做配置中心）。

确认后从 D1 开始，提示词见 §16.9。

### 16.9 D1 开工提示词（确认后使用）

```text
在 E:\java\lingxiao 实现工作流第四刀 D1：站内信。
先读 docs/08-workflow.md §16（方案与验收）、§13.8 的模块开关约定、AGENTS.md；
基线在 b1ab296 之后、工作区干净，mvn -o test 应为 370 项 / 63 类。

范围：
- V53 建 wf_message（见 §16.2 字段），不加委托表（D3 再做，编号 V54）；
- 事件：新任务到达（仅 assignee 任务）/ 退回 / 驳回 / 完成，都在 WfRuntimeService 的事务里写；
  候选组任务不发；
- 接口 /api/admin/workflow/message/**：list、unread-count、{id}/read、read-all；
- 后台 Navbar 加铃铛与未读红点 + 抽屉列表（中英文案）；
- 不改 B1 表单、B2 会签、B3 CMS 审核、C1~C4 的逻辑。

硬约束：关闭模块时接口 404、不建表；模块不依赖其它业务模块；迁移幂等；
单测覆盖“事件→消息”的映射（mock engine/business），预计 +4~6。

交付：代码 + 单测 + .local/wf-message-check.mjs + 既有六套脚本回归 +
后台构建 + 文档，commit 不 push。
```

### 16.10 D1 落地记录（2026-11-28，已完成）

| 方案 | 实际 | 原因 |
|---|---|---|
| 通知靠“事件” | 引擎补 `activeTasks(instanceId)`，每次动作后读当前活动任务再决定发给谁 | 引擎没开事件注册表；同事务里查一次最省，也顺手给 D2 催办留了口子 |
| 完成只通知发起人 | 完成 / 驳回 / 退回都通知发起人；**撤回不通知**（发起人自己操作的） | 少一条“你撤回了”的废话消息 |
| 候选任务不发 | 一致 | 部门群发是噪音 |
| 铃铛入口 | `Navbar` 的 `el-popover`（不引抽屉，避免改根布局），60 秒轮询未读数 | 模块关闭时接口 404，前端捕获后直接隐藏铃铛 |

**实现要点**

- `wf_message` 只存标题 + 短内容；`biz_id` 存流程实例 ID，点击消息按类型跳待办或我发起的。
- 办理类动作后统一走 `notifyActiveTasks`（跳过操作人自己）/ `notifyInitiator`，与业务回调同事务。
- 消息读取一律按 Token 里的 userId 过滤，不接受前端传 userId。

**实测**

```text
wf-message-check.mjs  19/19：
  发起 → 一级审批人未读 +1、task 消息、标题与实例 ID 正确、发起人 0 条
  标记已读 → 未读清零；一级同意 → 二级审批人收到 task
  二级同意 → 发起人收到 result（含意见）
  退回 → 发起人收到 return；候选任务不发消息
回归                  workflow 23 / form 23 / sign 28 / cms 25 / candidate 19 / return 18 / opinion 15 / mobile 11
mvn -o test           375 项 / 64 类（新增消息服务 3 项、通知映射 2 项）
后台构建              vite build 通过；check-i18n-keys 1698 键 missing=none
```

**踩到的两个坑**

1. 沙箱里 Java 一跑，前台 shell 就被 SIGTERM——只能把「起后端 + 跑脚本 + 杀进程」塞进同一
   后台任务，结果写文件再读。
2. 接口把 `Long` 序列化成字符串（雪花 ID 保精度），验证脚本里 `Number(userId)` 把 19 位 ID
   截成 `...000`，消息发给了不存在的用户。脚本里 ID 一律按字符串处理。

**已知限制**

- 只在后台（含移动端 H5 的接口）产生消息，没有邮件 / 短信 / App 推送。
- 消息不做合并与归档；量大之后再按 `sys.log.keepDays` 同款加清理。
- 开发库里留了一个验收用账号 `wfapprover` 与若干消息记录。

### 16.11 D2 落地记录（2026-11-28，已完成）

| 方案 | 实际 | 原因 |
|---|---|---|
| 催办留痕“写一条意见” | 每条待办任务各写一条（会签多人时），消息按人去重 | 会签下每个办理人都该在自己的任务里看到被催过 |
| 限频靠“最近一条 urge 消息” | `WfMessageService.lastUrgeAt(instanceId)` 查最近一条，28 分钟前允许 | 不建新表；消息就是催办记录 |
| 催办人名字 | 取登录人的昵称 | 意见与消息里显示“张三 催办了该流程”，比“发起人”可读 |

**实测**

```text
wf-urge-check.mjs  13/13：
  发起人催办 → 办理人未读 +1（urge 消息）、标题“催办：”、时间线出现“催办了该流程”
  30 分钟内重复催办被拒；非发起人催办被拒（1003）
  未认领候选任务催办被拒（“待认领”）；已结束流程催办被拒
回归              九套脚本全绿（含 D1 消息 19 条）
mvn -o test        379 项 / 64 类（新增催办 4 项：非发起人 / 未认领 / 成功 / 限频）
vite build         通过；check-i18n-keys 1701 键 missing=none
```

**已知限制**

- 限频是“实例级”，不是“人级”：会签里换人办理也不会重新计时。
- 催办只发站内信，没有短信 / 邮件。
- 没有催办次数统计与排行。

### 16.12 D3 落地记录（2026-11-28，已完成）

| 方案 | 实际 | 原因 |
|---|---|---|
| 待办查询直接带“委托人任务” | 引擎没有 `taskAssigneeIn`，改为：先查自己的，再对每个生效委托的委托人各查一页（最多 100），合并去重后按时间排序再切片 | 6.8 的 TaskQuery 只有单值 `taskAssignee`；代理人通常只有一两条规则，多查一两次可接受 |
| 范围过滤 | 合并后按行判断规则是否覆盖该流程，不覆盖的直接不展示 | 让“看得见但办不了”少发生；代价是分页可能少几条（已在限制里写明） |
| 代办留痕 | 办理前 `setAssignee(taskId, 代理人)`，意见前缀“（代 X 办理）” | 历史里 assignee 就是实际签字的人，查得到 |
| 防御 | `canActAs` 除了 SQL 过滤，再判一次状态与时间 | 委托是权限判断，宁可保守 |

**实测**

```text
wf-delegate-check.mjs  17/17：
  自委托与时间倒挂被拒；同时段重复规则被拒；规则显示生效中并带双方姓名
  代理人待办出现代办任务并标记“代 X”；委托人仍能看到；代办成功
  时间线 assignee 为代理人、意见含“代 管理员 办理”
  限定流程的规则在未到生效时间时代理人看不到
回归                  十套脚本全绿
mvn -o test            384 项 / 65 类（新增委托 5 项）
vite build             通过；check-i18n-keys 1725 键 missing=none
```

**已知限制**

- 代理人待办是“自己的 + 委托人的”合并分页，范围过滤后单页可能少于 pageSize。
- 候选任务不参与委托（没有 assignee，没有“代谁”）。
- 没有“委托到期提醒”，也没有委托历史版本。
- 同一委托人同一时段只允许一条启用规则（保存时按时间重叠拒绝）。

## 17. 流程设计器（bpmn-js，2026-12-03）

**位置**：后台「工作流 → 流程定义」工具栏「可视化设计」或行内「设计」，打开全屏弹窗 `components/WorkflowDesigner.vue`。没有做成独立路由，避免再占一个菜单和一套按钮权限。

**能力**

- 新建：从开始事件起步，拖拽用户任务、网关、结束事件；
- 编辑：按 `defId` 回显部署里的 BPMN 原文；
- 节点属性：名称、`flowable:assignee`、`flowable:candidateGroups`、`flowable:formKey`；
- 下载 XML；保存并部署（同一 `processKey` 重新部署，版本由引擎 +1）。

**接口**

| 方法 | 路径 | 权限 |
|---|---|---|
| GET | `/api/admin/workflow/process/{defId}/xml` | `platform:workflow:process:list` |
| POST | `/api/admin/workflow/process/import`（复用） | `platform:workflow:process:import` |

**关键实现**：bpmn-js 默认不认识 `flowable` 命名空间；直接 `modeling.updateProperties(el, { 'flowable:assignee': x })` 导出时属性会被丢掉，部署后节点没有办理人。因此在组件里内置了一份最小 moddle 描述符：

- `flowable:UserTask` 扩展 `assignee` / `candidateGroups` / `candidateUsers` / `formKey`；
- `flowable:Process` 扩展 `candidateStarterGroups`。

导出时 `xmlns:flowable` 也会自动补上。已用 `bpmn-moddle` 做 fromXML → toXML 往返验证。

**边界**

- 没有引入 properties panel；会签集合、完成比例、网关条件等高级属性仍需下载 XML 手改后上传。
- 不校验孤立节点、死循环；保存只保证 BPMN 能被引擎部署。

## 18. 审批人策略（2026-12-03）

**目标**：把“候选组只能是角色 / 部门”扩展成六种可用策略，设计器里选，BPMN 里落到标准属性，运行期由身份桥解析。

| 策略 | 设计器写给 BPMN | 运行期怎么算人 |
|---|---|---|
| 指定用户 | `flowable:assignee="{userId}"` | 直接派给该用户 |
| 发起人自选 | `flowable:assignee="${变量名}"` | 表单里的 user 字段作为流程变量，发起时定人 |
| 按角色 | `flowable:candidateGroups="role:{roleId}"` | 用户角色里含 `role:{id}` 即可见 |
| 按部门（含下级） | `flowable:candidateGroups="dept:{deptId}"` | 用户所在部门的**全部祖先**含该 id 即可见 |
| 部门负责人 | `flowable:candidateGroups="deptLeader:{deptId}"` | 用户名 / 昵称与 `sys_dept.leader` 相等，即拥有该组 |
| 按岗位 | `flowable:candidateGroups="post:{postId}"` | `sys_user_post` 里有该岗位即可见 |
| 流程表达式 | `flowable:candidateGroups="${表达式}"` | Flowable 用 JUEL 求值，返回值按逗号拆成候选组 |

**实现位置**

- 身份桥 `WorkflowIdentityBridge.candidateGroupsOf`：角色 + 部门祖先 + 岗位 + 部门负责人；
  `describeGroup` 同步支持 `post:` / `deptLeader:` 的可读名称。
- 设计器 `WorkflowDesigner.vue`：节点属性里改为“策略 + 值”，按策略写 `assignee` /
  `candidateGroups`，保存前清掉另一种，避免一个节点同时有两者。
- 运行期不需要新表：`taskCandidateGroupIn(groupKeys)` 仍然只查一次，多出来的组键只是让匹配面更宽。

**已知边界**

- `sys_dept.leader` 是文本字段，部门负责人按“用户名或昵称精确匹配”解析；重名会多给几个部门，宁漏不差。要更稳需要给 `sys_dept` 加 `leader_user_id` 并改部门表单。
- 表达式策略不校验语法；写错在部署或发起时由 Flowable 抛错，错误信息会原样返回。
- 发起人自选依赖表单里有 `user` 字段；没有表单的流程请用“指定用户”。

**验收**：`assignee-strategy-check.mjs` 42/42——六种策略各跑一遍「部署 → 发起 → 待办可见（发起人自选为已指派）→ 认领 → 办理 → 待办消失 → 删除定义」。

## 19. 简易审批流设计器：simpleModel 与转换规则（2026-12-03）

**定位**：面向业务人员的纵向卡片设计器，只支持「发起 → 审批 → 条件分支 → 结束」。
产物是一份 `simpleModel` JSON，由**后端**转成 BPMN 再部署；编辑器只认自己生成的 JSON，
不解析任意 BPMN。bpmn-js 专业模式保留给复杂编排。

### 19.1 simpleModel 结构

```json
{
  "processKey": "leave_simple",
  "name": "请假审批",
  "formKey": "leave_form",
  "categoryKey": "common",
  "nodes": [
    { "type": "start", "name": "发起" },
    {
      "type": "approver",
      "name": "主管审批",
      "strategy": "deptLeader",
      "value": "1"
    },
    {
      "type": "condition",
      "name": "金额判断",
      "branches": [
        {
          "name": "大于 5000",
          "field": "amount",
          "operator": ">",
          "value": "5000",
          "nodes": [
            { "type": "approver", "name": "总经理审批", "strategy": "role", "value": "1" }
          ]
        },
        {
          "name": "其它",
          "default": true,
          "nodes": [
            { "type": "approver", "name": "主管审批", "strategy": "deptLeader", "value": "1" }
          ]
        }
      ]
    },
    { "type": "end", "name": "结束" }
  ]
}
```

**节点类型**

| type | 必填字段 | 说明 |
|---|---|---|
| `start` | `name` | 只能一个，且必须是第一个 |
| `approver` | `name`、`strategy`、`value` | 一个节点一个审批人策略 |
| `condition` | `branches[]` | 2~5 个分支，必须有一个 `default: true` 且放最后 |
| `end` | `name` | 只能一个，且必须是最后一个 |

**审批人策略**（与专业模式六种一致）

| strategy | value 含义 | 生成属性 |
|---|---|---|
| `user` | 用户 ID | `flowable:assignee="123"` |
| `initiator` | 表单里的用户字段名 | `flowable:assignee="${approver}"` |
| `role` | 角色 ID | `flowable:candidateGroups="role:1"` |
| `dept` | 部门 ID（含下级） | `flowable:candidateGroups="dept:1"` |
| `deptLeader` | 部门 ID | `flowable:candidateGroups="deptLeader:1"` |
| `post` | 岗位 ID | `flowable:candidateGroups="post:1"` |
| `expression` | 已带 `${...}` 的表达式 | `flowable:candidateGroups="${...}"` |

### 19.2 转换规则

| 输入 | 输出 |
|---|---|
| 流程 | `<process id="{processKey}" name="{name}" isExecutable="true">`，`targetNamespace="http://lingxiao.com/workflow"` |
| `start` | `startEvent id="start"` |
| `approver` | `userTask id="approve_{n}" name="{name}"` + 上表的 `assignee` / `candidateGroups` |
| 顺序流转 | `sequenceFlow id="flow_{n}"`，按节点顺序串联 |
| `condition` | 前置 `exclusiveGateway id="gw_{n}"`，`default` 指向默认分支 |
| 条件分支 | 每个分支一条 `sequenceFlow`，带 `conditionExpression`：`${field op value}`；默认分支不写表达式 |
| 分支汇合 | `exclusiveGateway id="gw_{n}_join"`，各分支最后一个节点连到它，再继续后续节点 |
| `end` | `endEvent id="end"` |
| 图形 | 生成 `BPMNDiagram`：纵向布局，`x=180`，每个节点 `y` 递增 120，供以后在专业模式打开 |

**条件表达式的值处理**

- `amount`（number）→ `${amount > 5000}`；
- `title`（string）→ `${title == 'abc'}`，单引号转义；
- `enabled`（boolean）→ `${enabled == true}`；
- 操作符白名单：`>` `>=` `<` `<=` `==` `!=`；
- 字段必须在绑定表单的 schema 里，否则保存时拒绝。

**示例输出片段**

```xml
<userTask id="approve_1" name="主管审批" flowable:candidateGroups="deptLeader:1"/>
<sequenceFlow id="flow_1" sourceRef="start" targetRef="approve_1"/>
<exclusiveGateway id="gw_2" name="金额判断" default="flow_2_default"/>
<sequenceFlow id="flow_2_0" sourceRef="gw_2" targetRef="approve_2">
  <conditionExpression xsi:type="tFormalExpression"><![CDATA[${amount > 5000}]]></conditionExpression>
</sequenceFlow>
```

### 19.3 校验规则

| 规则 | 失败提示 |
|---|---|
| `processKey` 匹配 `^[A-Za-z][A-Za-z0-9_]{1,63}$` | 流程标识必须以字母开头，只含字母、数字、下划线，2~64 位 |
| 首节点必须是 `start`，末节点必须是 `end`，各一个 | 流程必须以发起开始、以结束收尾 |
| 至少一个 `approver` | 至少需要一个审批节点 |
| 审批节点 `strategy` 在枚举内、`value` 非空 | 审批人策略未配置 |
| `user` / `role` / `dept` / `deptLeader` / `post` 的 value 必须是正整数 | 请填写正确的 ID |
| `initiator` 的 value 匹配变量名，且字段在表单里是 `user` 类型 | 发起人自选需要表单里有用户字段 |
| `expression` 必须 `${...}` 包裹 | 表达式需以 `${` 开头、`}` 结尾 |
| 条件分支 2~5 个，恰好一个默认分支且在最后 | 条件分支需要且只能有一个默认分支 |
| 条件字段在表单 schema 里，操作符在白名单 | 条件字段或操作符不合法 |
| 嵌套深度 ≤ 3，节点总数 ≤ 30 | 流程过于复杂，请用专业模式 |

### 19.4 接口与存储

| 项 | 内容 |
|---|---|
| 保存并部署 | `POST /api/admin/workflow/process/simple`，body 即 simpleModel；权限 `platform:workflow:process:import` |
| 读取回显 | `GET /api/admin/workflow/process/{defId}/simple-model`；权限 `platform:workflow:process:list` |
| 存储 | `wf_process_def` 新增 `simple_model` LONGTEXT（V56）；每次保存生成新版本时写入 |
| 非简易流程 | 该列为空，接口返回 1001（BAD_REQUEST）「该流程由专业模式创建，请使用 BPMN 设计器编辑」 |
| 部署 | 生成 XML 后复用 `importBpmn`，版本、部署记录、实例隔离逻辑不变 |

### 19.5 明确不做（v1）

- **会签 / 或签**：多实例需要“用户集合”变量，而候选组策略给的是组键；强行混用会得到
  “看起来会签、实际只有一个人能办”的假象。需要会签请用专业模式。
- **抄送**：系统尚无抄送功能，不在这一刀里造。
- **并行网关 / 子流程 / 定时 / 服务任务**：属于专业模式。
- **BPMN → simpleModel 反解**：只认自己存下的 JSON，外部 BPMN 不反解。

### 19.6 验收口径

1. 简易设计器建「发起 → 主管审批 → 金额条件（>5000 走总经理，否则结束）→ 结束」，保存部署；
2. 发起后按金额走两条路径，待办分别落到部门负责人 / 角色；
3. 读回 `simple-model` 与保存内容一致；专业模式打开同一流程能看到生成的图；
4. 非简易流程读取返回 1001；非法 JSON（缺默认分支、字段不存在）保存被拒绝。

### 19.7 实现与验收（2026-12-03）

| 层 | 落点 |
|---|---|
| 接口 | `WfSimpleModelController`：`POST /simple`、`GET /{defId}/simple-model` |
| 转换 | `WfSimpleModelService`：校验 → 生成 BPMN（含 DI）→ `importBpmn` → 回写 `simple_model` |
| 存储 | `V56__workflow_simple_model.sql`；`WfProcessDef.simpleModel`；列表 VO 增加 `simple` 标记 |
| 前端 | `SimpleWorkflowDesigner.vue`（竖向卡片 + 抽屉）、`SimpleFlowNodes.vue`（递归节点/分支）；流程定义页加「简易设计」与行内「简易编辑」 |
| 文案 | `page.workflow.simple.*` 中英文各 30 个键 |

**后端脚本验收**（`.local/simple-model-check.mjs`，24/24）：

- 保存「发起 → 主管审批(deptLeader:1) → 天数条件(>3 走 role:1，否则默认) → 结束」，生成 v1；
- 回显节点 4 个、分支 2 个且默认分支在最后；
- 生成的 XML 含 `exclusiveGateway`、`${days > 3}`、`deptLeader:1`、`role:1` 与 DI；
- 5 天：主管审批 → 总经理审批 → 流程 completed；2 天：主管审批后直接 completed；
- 缺默认分支、字段不存在均返回 1001；`demo_leave`（专业模式）读取简易模型返回 1001；
- 清理流程定义成功。

**界面验收**（`.local/pw/simple-ui-check.cjs`，14/14）：

- 工具栏「简易设计」打开设计器，发起 / 结束与加号正常；
- 抽屉把审批人配成「部门负责人：1」，卡片元信息即时更新；
- 打开已有简易流程能回显条件与两个分支；改名保存后提示「已保存，生成版本」，新版本回显新节点名；
- 页面无 JS 报错。

**回归**：`mvn test` 394 项 / 67 类全绿；admin `vite build` 通过。

**已知限制**：生成的图是单列纵向布局，条件分支在专业模式里会出现长连线；
v1 不支持会签、或签、抄送、并行网关与 BPMN 反解。
