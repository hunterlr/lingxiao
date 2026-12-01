# 14 · 多数据库兼容（MySQL / PostgreSQL / 国产数据库）

> 目标：同一套业务代码与领域模型，可部署在 **MySQL 5.7/8.0、PostgreSQL 12~16、达梦 DM8、人大金仓 KingbaseES V8**，并为神通、瀚高、openGauss/GaussDB、OceanBase 等保留适配位。
>
> 原则：**业务不写数据库方言；DDL 由统一模型生成；差异收敛到 Dialect SPI 与厂商迁移脚本。**

---

## 1. 兼容分级

| 级别 | 数据库 | 承诺 | 验证方式 |
|---|---|---|---|
| L1 完全支持 | MySQL 5.7 / 8.0 | 功能全量、性能基线、CI 每次跑 | Testcontainers + 集成测试 |
| L1 完全支持 | PostgreSQL 12~16 | 功能全量、性能基线、CI 每次跑 | Testcontainers + 集成测试 |
| L2 认证支持 | 达梦 DM8 | 核心功能、信创环境验收 | 厂商环境 / 客户环境 +  nightly |
| L2 认证支持 | 人大金仓 KingbaseES V8（PG 模式） | 核心功能、信创环境验收 | 厂商环境 / 客户环境 + nightly |
| L3 适配支持 | 神通、瀚高、openGauss/GaussDB、OceanBase、TiDB | 按项目适配，不承诺全量 | 项目制验证 |
| 不承诺 | SQL Server、Oracle | 如需，单独评估 | — |

> 国产库版本差异大，必须锁定具体版本（如 DM8 8.1.x、KingbaseES V8R6），并在合同中写明。

---

## 2. 总体架构

```mermaid
flowchart TB
  APP["业务代码<br/>MyBatis-Plus / XML"] --> DIALECT["DatabaseDialect SPI"]
  APP --> MP["MyBatis-Plus<br/>分页 / 租户 / 逻辑删除"]
  DIALECT --> MYSQL["MySQL Dialect"]
  DIALECT --> PG["PostgreSQL Dialect"]
  DIALECT --> DM["DM Dialect"]
  DIALECT --> KB["Kingbase Dialect"]
  DIALECT --> OTHER["其他 Dialect"]
  MYSQL --> DB1[("MySQL")]
  PG --> DB2[("PostgreSQL")]
  DM --> DB3[("DM8")]
  KB --> DB4[("KingbaseES")]
  OTHER --> DB5[("openGauss / OceanBase ...")]

  GEN["Canonical Schema<br/>schema.yaml"] --> TPL["DDL 生成器"]
  TPL --> MIG1["db/migration/mysql"]
  TPL --> MIG2["db/migration/postgresql"]
  TPL --> MIG3["db/migration/dm"]
  TPL --> MIG4["db/migration/kingbase"]
```

**三层隔离：**

1. **ORM 层**：MyBatis-Plus 统一分页、租户、逻辑删除；`DbType` 自动识别。
2. **方言层**：`DatabaseDialect` 提供函数、分页、JSON、Upsert、树查询等差异。
3. **DDL 层**：统一 schema 模型生成各厂商迁移脚本，Flyway 按厂商执行。

---

## 3. 关键设计决策

| 决策 | 结论 | 原因 |
|---|---|---|
| 主键 | **应用侧雪花 ID**（`IdType.ASSIGN_ID`） | 不依赖自增 / 序列，跨库、迁移、分片都稳定 |
| 时间 | 应用侧填充 `create_time/update_time` | 不依赖 `ON UPDATE CURRENT_TIMESTAMP` / 触发器 |
| 布尔 | `smallint` 0/1 | MySQL `tinyint(1)`、PG `boolean`、DM `number(1)` 差异大 |
| JSON | 逻辑类型 JSON，物理按厂商映射 | MySQL `json`、PG `jsonb`、DM/金仓 `clob`/`json` |
| 树结构 | **闭包表 / 递归查询二选一** | 不依赖 MySQL `find_in_set` |
| 全文检索 | 统一走搜索服务（ES）或应用层 | 各库全文语法差异大 |
| 自增 / 序列 | 禁用 | 跨库 DDL 与数据迁移成本高 |
| 存储过程 / 触发器 | 禁用 | 难移植、难调试 |
| 窗口函数 / CTE | 仅 MySQL 8 / PG / DM 新版本使用 | MySQL 5.7 不支持，需降级实现 |
| 标识符 | 小写下划线，不加引号 | PG 会折叠大小写，避免 "User" / user 问题 |

---

## 4. 类型映射

| 逻辑类型 | MySQL | PostgreSQL | 达梦 DM8 | 人大金仓 | 备注 |
|---|---|---|---|---|---|
| BIGINT | `bigint` | `bigint` | `bigint` | `bigint` | 雪花 ID |
| INT | `int` | `integer` | `int` | `integer` | |
| SMALLINT | `smallint` | `smallint` | `smallint` | `smallint` | 布尔 0/1 |
| DECIMAL | `decimal(18,2)` | `numeric(18,2)` | `decimal(18,2)` | `numeric(18,2)` | 金额 |
| VARCHAR | `varchar(n)` | `varchar(n)` | `varchar(n)` | `varchar(n)` | 长度按字符 |
| TEXT | `longtext` | `text` | `clob` | `text` | 正文 |
| DATETIME | `datetime` | `timestamp` | `timestamp` | `timestamp` | 应用填充 |
| DATE | `date` | `date` | `date` | `date` | |
| BOOLEAN | `smallint` | `smallint` | `smallint` | `smallint` | 0/1 |
| JSON | `json` | `jsonb` | `clob` / `json` | `jsonb` / `text` | 能力探测 |
| BLOB | `longblob` | `bytea` | `blob` | `bytea` | 少用，文件走对象存储 |
| CHAR | `char(n)` | `char(n)` | `char(n)` | `char(n)` | 状态位 |

**DDL 生成规则：**

- 不使用 `unsigned`、`zerofill`、`enum`、`set`、`tinyint(1)`。
- 不使用 `AUTO_INCREMENT`；主键由应用生成。
- 不使用 `ON UPDATE CURRENT_TIMESTAMP`；由 `MetaObjectHandler` 填充。
- 注释：MySQL 用列内 `COMMENT`，PG/DM/金仓用 `COMMENT ON COLUMN`。
- 索引：统一 `CREATE INDEX`；不使用 PG 部分索引、MySQL 前缀索引等特性，除非厂商脚本单独处理。
- 字符集：MySQL `utf8mb4`；PG/DM/金仓用数据库默认 UTF-8。
- Schema：PG/金仓 `public`，DM 用用户 Schema，MySQL 用 database；通过配置指定。

---

## 5. 禁止使用的方言特性

| 特性 | 问题 | 替代 |
|---|---|---|
| `AUTO_INCREMENT` / `SERIAL` | 各库语法不同 | 雪花 ID |
| `ON DUPLICATE KEY UPDATE` | MySQL 专属 | 先查后写 / `MERGE` 方言 / 唯一约束 + 重试 |
| `INSERT IGNORE` / `REPLACE INTO` | MySQL 专属 | 唯一约束 + 捕获异常 |
| `LAST_INSERT_ID()` | MySQL 专属 | 应用生成 ID |
| `find_in_set()` | MySQL 专属 | 闭包表 / 递归查询 / 应用层 |
| `group_concat()` | MySQL 专属 | `string_agg` / `listagg` 方言 / 应用层聚合 |
| `date_format()` | MySQL 专属 | `to_char` 方言 / 应用层格式化 |
| `ifnull()` | MySQL 专属 | `coalesce()`（多数库支持） |
| `now()` / `sysdate` | 语法不同 | 应用时间 |
| `limit` / `rownum` | 分页语法不同 | MyBatis-Plus 分页 |
| `json_extract()` | 各库不同 | JSON Dialect / 应用层解析 |
| `match ... against` | MySQL 全文 | ES / 应用层搜索 |
| `unsigned` | MySQL 专属 | 普通整数 + 校验 |
| `tinyint(1)` | 语义不同 | `smallint` |
| `enum` / `set` | MySQL 专属 | `varchar` + 字典 |
| `engine=InnoDB` | MySQL 专属 | 厂商 DDL 脚本处理 |
| 窗口函数 | MySQL 5.7 不支持 | 应用层 / 降级 SQL |
| CTE | MySQL 5.7 不支持 | 临时表 / 应用层 |
| 存储过程 / 触发器 | 难移植 | 应用层 |
| `@变量` | MySQL 会话变量 | 参数化 SQL |

> 代码评审 checklist：出现上述关键字，必须走 Dialect 或厂商脚本，不能散落在业务 Mapper。

---

## 6. Dialect SPI

```java
public interface DatabaseDialect {

    DatabaseVendor vendor();

    /** 分页 SQL 由 MyBatis-Plus 处理，这里只处理特殊场景 */
    String limit(String sql, long offset, long size);

    /** 树查询：find_in_set 替代 */
    String findInSet(String column, String value);

    /** JSON 取值 */
    String jsonExtract(String column, String path);

    /** 日期格式化 */
    String dateFormat(String column, String pattern);

    /** 字符串聚合 */
    String groupConcat(String column, String separator);

    /** Upsert */
    String upsert(String table, List<String> columns, List<String> conflictColumns);

    /** 当前时间（仅特殊场景，优先应用时间） */
    String currentTimestamp();

    /** 标识符引用 */
    String quote(String identifier);

    /** 数据库能力 */
    DbCapabilities capabilities();
}

public class DbCapabilities {
    private boolean json;
    private boolean jsonIndex;
    private boolean fullText;
    private boolean windowFunction;
    private boolean cte;
    private boolean upsert;
    private boolean returning;
}
```

**注册与选择：**

```java
@Component
public class DialectRegistry {
    private final Map<DatabaseVendor, DatabaseDialect> dialects;

    public DatabaseDialect current() {
        return dialects.get(DatabaseVendorHolder.get());
    }
}
```

- 启动时通过 `DatabaseMetaData.getDatabaseProductName()` 识别厂商。
- 支持配置覆盖：`lx.db.vendor=mysql|postgresql|dm|kingbase|opengauss`。
- 识别失败直接启动失败，不允许“猜”。

---

## 7. MyBatis-Plus 配置

```java
@Bean
public MybatisPlusInterceptor mybatisPlusInterceptor(DatabaseDialect dialect) {
    MybatisPlusInterceptor interceptor = new MybatisPlusInterceptor();

    PaginationInnerInterceptor pagination =
        new PaginationInnerInterceptor(dialect.dbType());
    pagination.setMaxLimit(500L);
    interceptor.addInnerInterceptor(pagination);

    interceptor.addInnerInterceptor(new TenantLineInnerInterceptor(...));
    interceptor.addInnerInterceptor(new OptimisticLockerInnerInterceptor());
    interceptor.addInnerInterceptor(new BlockAttackInnerInterceptor());
    return interceptor;
}
```

`DbType` 映射：

| 厂商 | MyBatis-Plus `DbType` |
|---|---|
| MySQL | `MYSQL` |
| PostgreSQL | `POSTGRE_SQL` |
| 达梦 | `DM` |
| 人大金仓 | `KINGBASE_ES` |
| openGauss | `OPENGAUSS` / `GAUSS` |
| OceanBase | `OCEAN_BASE` |
| TiDB | `TIDB` |

**注意：**

- 分页插件必须显式指定 `DbType`，不要依赖自动探测（多数据源下会错）。
- 逻辑删除、乐观锁、租户插件与厂商无关，可复用。
- 多数据源（主从 / 租户独立库）时，每个数据源绑定自己的 `DatabaseDialect`。

---

## 8. DDL 与迁移

### 8.1 统一 Schema 模型

```yaml
# db/schema/cms.yaml
table: cms_content
comment: CMS内容
columns:
  - name: content_id
    type: bigint
    primaryKey: true
    comment: 内容ID
  - name: tenant_id
    type: bigint
    notNull: true
    default: 0
  - name: title
    type: varchar
    length: 255
    notNull: true
  - name: ext_json
    type: json
    nullable: true
  - name: publish_time
    type: datetime
indexes:
  - name: idx_content_cat
    columns: [tenant_id, site_id, category_id, status, publish_time]
```

生成器输出：

```text
db/migration/mysql/cms/V1.0.0__cms_content.sql
db/migration/postgresql/cms/V1.0.0__cms_content.sql
db/migration/dm/cms/V1.0.0__cms_content.sql
db/migration/kingbase/cms/V1.0.0__cms_content.sql
```

### 8.2 Flyway 按厂商执行

```java
String vendor = DatabaseVendorHolder.get().code(); // mysql / postgresql / dm / kingbase
List<String> locations = enabledModules.stream()
    .map(m -> "classpath:db/migration/" + vendor + "/" + m)
    .collect(Collectors.toList());

Flyway.configure()
    .dataSource(dataSource)
    .locations(locations.toArray(new String[0]))
    .table("flyway_" + vendor + "_history")
    .baselineOnMigrate(true)
    .load()
    .migrate();
```

- 每个厂商独立 history 表，互不干扰。
- 同一版本号在各厂商目录中保持一致，便于对账。
- 迁移脚本只前进，不修改历史。
- 生成器 + 人工评审：自动生成后必须 diff 审查，尤其是索引、默认值、注释。

### 8.3 为什么不用纯 Flyway 手写四套

- 30+ 表 × 4 厂商，手写必然漂移。
- 用统一模型生成，保证字段、索引、注释一致。
- 厂商特殊语法（DM 的 `clob`、PG 的 `jsonb`、金仓的 `jsonb`）在模板中处理。
- 如团队更倾向 Liquibase，可用 `dbms` 属性做同样的事；本项目选 Flyway + 生成器，原因是国产库支持更直接、SQL 可控。

---

## 9. 树结构：不要用 `find_in_set`

RuoYi 用 `ancestors` + `find_in_set` 查子树，这在 MySQL 可用，PG/DM 不可移植。

**方案 A：闭包表（推荐，兼容 MySQL 5.7）**

```sql
CREATE TABLE sys_dept_closure (
  ancestor_id   bigint NOT NULL,
  descendant_id bigint NOT NULL,
  depth         int NOT NULL,
  PRIMARY KEY (ancestor_id, descendant_id)
);
```

- 新增部门：插入自身 + 所有祖先关系。
- 移动部门：重算子树闭包。
- 查子树：`where ancestor_id = ?`。
- 查祖先：`where descendant_id = ?`。
- 跨库、索引友好、层级深也稳定。

**方案 B：递归 CTE**

- MySQL 8 / PG / DM 新版本支持；MySQL 5.7 不支持。
- 适合层级浅、查询少的场景。

**结论：** 部门、栏目、评论、菜单等树结构统一用闭包表；`ancestors` 字段仅用于展示 / 兼容。

---

## 10. JSON 字段

| 能力 | MySQL | PostgreSQL | DM8 | Kingbase |
|---|---|---|---|---|
| 原生 JSON | `json` | `jsonb` | 部分版本 `json` / `clob` | `jsonb` / `text` |
| 取值 | `json_extract` | `->` / `->>` | 厂商函数 / 应用层 | `->` / `->>` |
| 索引 | 生成列 + 索引 | GIN / 表达式索引 | 有限 | GIN / 表达式索引 |
| 更新 | `json_set` | `jsonb_set` | 应用层 | `jsonb_set` |

**策略：**

- 逻辑类型 `JSON`，物理映射由 Dialect 决定。
- 不支持原生 JSON 的库，存 `clob/text`，应用层 Jackson 解析。
- 高频查询字段抽生成列 / 独立列；不要依赖 JSON 做复杂查询。
- 全文检索走 ES，不依赖各库 JSON 全文能力。

---

## 11. 分页、排序、大小写

| 问题 | 处理 |
|---|---|
| 分页 | MyBatis-Plus `PaginationInnerInterceptor`，显式 `DbType` |
| 深分页 | 游标 / 延迟关联；限制最大页 |
| 排序 | 字段白名单；NULL 排序显式指定（`nulls last` 方言） |
| 大小写 | 标识符小写下划线；字符串比较统一 `lower()` 或数据库排序规则 |
| `LIKE` 大小写 | MySQL 默认不敏感、PG 敏感；需要时 `lower(column) like lower(?)` |
| 空字符串 vs NULL | 统一用 NULL 表示“无”，避免 Oracle 式空串歧义 |
| 时间时区 | 应用统一 `Asia/Shanghai`，数据库存 `timestamp` / `datetime`，不依赖库默认时区 |

---

## 12. 连接与驱动

| 厂商 | 驱动类 | URL 示例 | 校验 SQL |
|---|---|---|---|
| MySQL 8 | `com.mysql.cj.jdbc.Driver` | `jdbc:mysql://host:3306/db?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai` | `select 1` |
| MySQL 5.7 | `com.mysql.cj.jdbc.Driver` | 同上 | `select 1` |
| PostgreSQL | `org.postgresql.Driver` | `jdbc:postgresql://host:5432/db?currentSchema=public` | `select 1` |
| 达梦 DM8 | `dm.jdbc.driver.DmDriver` | `jdbc:dm://host:5236/DB` | `select 1 from dual` |
| 人大金仓 | `com.kingbase8.Driver` | `jdbc:kingbase8://host:54321/db?currentSchema=public` | `select 1` |
| openGauss | `org.opengauss.Driver` | `jdbc:opengauss://host:5432/db` | `select 1` |

**连接池配置差异：**

- 达梦 / 金仓需要确认 `validationQuery`、`testWhileIdle`、事务隔离级别。
- 国产库驱动版本必须与数据库版本匹配，驱动放 `lib` 或私服，注意 License。
- 连接串参数不要硬编码在代码；走配置中心 / 环境变量。
- 读写分离：主从同厂商；跨厂商不做主从。

---

## 13. 多库 CI

```yaml
# 矩阵示意
test:mysql57:   { image: mysql:5.7 }
test:mysql80:   { image: mysql:8.0 }
test:postgres:  { image: postgres:16 }
test:dm:        { runner: dm8-runner }       # 厂商环境 / 自建 runner
test:kingbase:  { runner: kingbase-runner }  # 厂商环境 / 自建 runner
```

**每个库都跑：**

- Flyway 从空库迁移。
- 从上一版本升级迁移。
- 同一套 Mapper 集成测试。
- 分页、排序、树查询、JSON、租户、逻辑删除。
- 性能基线（关键列表 / 详情 / 写入）。
- 备份恢复演练（至少 nightly）。

**国产库策略：**

- 开发期用 Docker / 虚拟机；没有官方镜像的，用厂商提供的测试环境。
- nightly 跑全量；PR 阶段至少跑 MySQL + PG。
- 发版前在客户同版本环境做验收。

---

## 14. 信创与合规

| 项 | 检查 |
|---|---|
| 操作系统 | 麒麟 / 统信 / 欧拉，JDK 8/11/17 对应版本 |
| CPU | x86 / ARM（鲲鹏 / 飞腾），驱动与 JNI 库要匹配 |
| 数据库 | DM8 / KingbaseES 具体版本、补丁号 |
| 驱动许可 | 厂商授权、是否允许随产品分发 |
| 加密 | 国密 SM2/SM3/SM4（如需要），与现有 BCrypt/AES 并存 |
| 审计 | 数据库审计、应用审计、日志留存 |
| 等保 | 身份鉴别、访问控制、安全审计、数据完整性 |
| 性能 | 国产库在目标硬件上的基线，不能只看 x86 开发机 |
| 迁移 | 从 MySQL 迁移到达梦 / 金仓的工具与校验 |

---

## 15. 风险与对策

| 风险 | 对策 |
|---|---|
| 四套 DDL 漂移 | 统一 schema 模型生成 + CI diff |
| 业务 SQL 夹带方言 | 代码评审 + SQL 静态检查 + 多库集成测试 |
| 国产库版本差异 | 锁定版本、厂商支持、客户环境验收 |
| 驱动 / License 问题 | 提前采购 / 确认分发权 |
| 性能不达标 | 索引、分页、缓存、SQL 重写；国产库单独压测 |
| JSON / 全文能力弱 | 应用层解析 + ES |
| 树查询性能 | 闭包表 + 索引 |
| 迁移数据不一致 | 行数 / 金额 / 引用 / 文件四类校验 |
| 多数据源下 DbType 错 | 每个数据源显式绑定 Dialect |
| 事务隔离差异 | 统一隔离级别，关键场景显式锁 |

---

## 16. 验收清单

- [ ] 同一份代码在 MySQL 5.7 / 8.0 / PG 16 启动并通过集成测试。
- [ ] 达梦 DM8、人大金仓 V8 在客户环境完成核心流程。
- [ ] 空库迁移 + 升级迁移均通过。
- [ ] 分页、排序、树查询、JSON、租户隔离无方言报错。
- [ ] 关键接口性能达到基线。
- [ ] 备份恢复演练成功。
- [ ] 驱动 License 明确。
- [ ] 数据库文档（表、字段、索引、注释）自动生成。

---

## 17. 施工方案：把现有代码带到 MySQL / PostgreSQL / 达梦（2026-11-30 草拟，待确认）

前十六节是设计目标；这一节是对**现在这套代码**（V1~V55、55 个迁移、纯注解 SQL）的落地取舍。
先给结论：不重写 DDL 生成器，走「**转换现有迁移 + 方言收敛到少数几个点**」的路线。

### 17.1 现状盘点（2026-11-30 实测）

| 项 | 数量 | 说明 |
|---|---|---|
| Flyway 迁移文件 | 55 个 | V1~V55，分布在 system / file / job / generator / cms / member / i18n / workflow 八个目录 |
| 含 `ENGINE=InnoDB` | 24 个 | MySQL 专属表选项 |
| 含 `NOW(3)` | 40 个 | INSERT 初始数据用 |
| 含 `LIMIT` 的业务 SQL | 4 处 | `CmsArticleMapper` 定时扫描、`CmsArticleVersionMapper` 取最新版本、`CmsPortalContentService`（`last("LIMIT 9")`）、`I18nPackService`（两处 `LIMIT 1`） |
| 含 `ON DUPLICATE KEY UPDATE` | 1 处 | `I18nMissingLogMapper` 命中次数累加 |
| 含 `find_in_set` / `group_concat` / `date_format` | 0 | 只有注释里提到“不用”，代码干净 |
| Mapper XML | 0 | 全部注解 SQL，审查面小 |
| MyBatis-Plus `DbType` | 硬编码 `MYSQL` | `MybatisPlusConfig`，注释里就写着“后续多库动态判断” |
| Flyway history 表 | 默认 `flyway_schema_history` | 三库共用一个表名会串，需要按厂商分表 |

结论：**代码侧方言点很少**（4 处 LIMIT + 1 处 upsert + 1 处 DbType），大头在 55 个迁移脚本。

### 17.2 路线选择

| 路线 | 做法 | 评价 |
|---|---|---|
| A. 统一 Schema 模型 + 生成器（§8.1） | 把 55 张表逆向成 YAML，再生成三套 DDL | 理论最干净，但要先逆向 55 个迁移，错了就是静默漂移；本期不做 |
| B. 只给 PG/DM 基线 + 从 V56 起双写 | 新装用户导入基线，历史不重放 | 省事，但“版本历史”断在 V55，升级路径不可追溯 |
| **C. 转换现有迁移为三套脚本（推荐）** | 写一个一次性转换脚本，把 55 个 MySQL 迁移按规则转成 PG / DM 语法，人工抽检后落盘 | 保留完整升级链；转换规则明确（见 17.4），一次性成本可控；以后新增迁移按“先 MySQL，再跑转换 + 抽检” |
| D. 只支持 MySQL | — | 与文档承诺冲突 |

**为什么选 C**：仓库已经维护了 55 个可执行迁移，这是资产；路线 B 等于把它扔掉。转换脚本可以复用给后续每个新迁移，且转换结果能直接拿 PG 实例跑起来验证。

### 17.3 切片

| 刀 | 内容 | 验收 |
|---|---|---|
| **M1 方言底座** | `DatabaseVendor` + 启动时从 JDBC URL / metadata 识别（可用 `lx.db.vendor` 覆盖）；MyBatis-Plus `DbType` 跟着变；Flyway 按厂商选 locations 与 history 表名 | MySQL 上行为完全不变；故意配错 vendor 时**启动失败**而不是猜 |
| **M2 清理业务 SQL 方言点** | 4 处 `LIMIT` 改成 MyBatis-Plus 分页或方言方法；`ON DUPLICATE` 改“先查后写 + 唯一键重试”；`findInSet` 类工具方法进方言接口 | MySQL 现有 384 项测试与十套脚本全绿；`grep LIMIT/ON DUPLICATE` 在业务代码里归零 |
| **M3 PostgreSQL** | 转换脚本 `tools/sql-convert` + 55 个 PG 迁移落 `db/migration-postgresql/<module>/`（**不是** `<module>/postgresql/`，原因见 17.11）；本地起 PG 16 实跑 Flyway + 登录 + 工作流冒烟 | PG 全新库能迁移到 V55、登录成功、发起/审批一条流程 |
| **M4 达梦 DM8** | 独立转换器 `convert-to-dm.mjs`；55 个脚本落 `db/migration-dm/<module>/`，另有整库脚本 `deploy/sql/lingxiao-1.4.0-dm.sql` | **没有 DM 实例**：只交付脚本与适配代码，不写“已支持”；验证入口与风险见 §17.12 |
| **M5 交付物** | `application-postgresql.yml` / `application-dm.yml`、`deploy/sql/init-db-postgresql.sql`、README 三库启动说明、CI 加 PG service | 打包与文档齐；DM 走客户环境验收 |

### 17.4 转换规则（MySQL → PG / DM）

| MySQL | PostgreSQL | 达梦 DM8 |
|---|---|---|
| `bigint NOT NULL AUTO_INCREMENT` | 禁用自增，已是雪花 ID，直接去掉 | 同 PG |
| `datetime(3)` | `timestamp(3)` | `timestamp(3)` |
| `longtext` / `mediumtext` | `text` | `clob` |
| `tinyint` / `smallint`（0/1 布尔） | `smallint` | `smallint` |
| `json` | `jsonb` | `clob`（DM8 的 JSON 支持不稳定，按文本存，读取走应用层） |
| 列内 `COMMENT 'x'` | 拆成 `COMMENT ON COLUMN t.c IS 'x'` | 同 PG |
| `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4` | 删除 | 删除 |
| `ON UPDATE CURRENT_TIMESTAMP` | 本来就没有（应用填充），确认后删除 | 同 PG |
| `NOW(3)` | `now()` | `now()` |
| `INSERT ... SELECT ... WHERE NOT EXISTS` | 保留（标准 SQL） | 保留 |
| `LIMIT n` | 保留 | DM8 需 `FETCH FIRST n ROWS ONLY`，由方言层处理 |
| 索引 / 唯一键 DDL | 语法一致，保留 | 语法一致，保留（`USING BTREE` 删除） |

**不转换的部分**：`flyway_schema_history` 由 Flyway 自己建；`ACT_*` 由 Flowable 按厂商脚本自建（它自带 mysql / postgresql / dm 三套 DDL，无需我们管）。

### 17.5 代码改动点

实际实现（M1 落地）：

```java
public enum DatabaseVendor { MYSQL("mysql","flyway_schema_history"), POSTGRESQL(...), DM(...), KINGBASE(...) }

public final class DatabaseVendors {
    static DatabaseVendor resolve(String configured, String productName);
}
```

- 识别顺序：`lx.db.vendor` 配置 → `DatabaseMetaData.getDatabaseProductName()` → 不认识直接启动失败。
- `MybatisPlusConfig` 产出 `databaseVendor` Bean，分页 `DbType` 按厂商映射（MYSQL / POSTGRE_SQL / DM / KINGBASE_ES）。
- `ModuleMigrationLocations` 增加方言维度：**平行目录** `classpath:db/migration-<vendor>/<module>`（非 MySQL 厂商必走此目录；MySQL 永远走 `db/migration/<module>`，现有目录不动，等于天然兼容）。
- history 表名由 `DatabaseVendor.historyTable()` 提供，`LxFrameworkAutoConfiguration` 写进 Flyway 配置。
- `ON DUPLICATE` 那处改成「先查 → 有则 update 累加 → 无则 insert，唯一键冲突时重试一次」，三库同一套代码。

### 17.6 验证矩阵与前提

| 库 | 版本 | 怎么验 | 前提 |
|---|---|---|---|
| MySQL | 5.7（本机） | 现有 393 项测试 + 十套脚本，行为必须完全不变 | 无 |
| MySQL | 8.0 | 同 5.7，另跑一次 Flyway + 冒烟 | 需要 8.0 实例（本机只有 5.7，需下载或 Docker） |
| PostgreSQL | 16 | Flyway 全量迁移 + 登录 + 一条审批流程 + 门户只读接口 | 需要 PG 实例；可下载 Windows 便携版在本机 5433 起一套 |
| 达梦 DM8 | 8.1.3+ | 用 disql 执行 `deploy/sql/lingxiao-1.4.0-dm.sql` + 登录 + 审批（Flyway Community 不支持 DM） | **需要 DM 实例与驱动**，本机没有；当前只有静态检查，标注未验证 |

> 说明：Flowable 自带 DM 的建表脚本，但**我们没有 DM 实例，不能声称“支持”**；文档里只能写“适配代码与脚本已就绪，待环境验证”。

### 17.7 风险

| 风险 | 对策 |
|---|---|
| 转换脚本产出静默错误（默认值、注释、索引名） | 转换后逐表 diff 字段数 / 索引数；PG 实例真跑一遍才算过 |
| 大小写敏感：PG 折叠未加引号的标识符 | 现有 DDL 全部小写下划线、无引号，天然安全；转换脚本禁止加引号 |
| `LIMIT` / 分页在 DM 上不同 | 方言层出 `limit` 方法；分页统一走 MyBatis-Plus |
| 布尔 / JSON 语义 | 布尔坚持 `smallint 0/1`；JSON 在 DM 退化为 `clob`，读写都走应用层 |
| 达梦无实例，无法验收 | 明确标注 L2 未验证，不写进“已支持” |
| 时间函数 `NOW(3)` 在 PG 是 `now()` | 转换规则固定；新迁移禁止 `NOW(3)`，用应用侧时间或 `now()` |
| 55 个迁移后续新增要维护三份 | 转换脚本纳入仓库，CI 校验“MySQL 有、PG 缺”的版本差 |

### 17.8 需要你确认的 5 件事

1. **路线 C（转换现有迁移）**（推荐）／路线 B（基线 + 增量）／路线 A（Schema 生成器）。
2. **本期范围**：MySQL 8 + PostgreSQL 16 + 达梦 DM8（推荐）／先只做 MySQL + PG，达梦下期。
3. **是否允许我下载 PostgreSQL 便携版**（约 300MB）在本机 5433 起实例做实测（推荐允许）；不允许则 PG 只能静态审查，不算验收。
4. **达梦实例**：有可用 DM8 连接（主机/端口/账号）／没有，本期只交付脚本并标注未验证（推荐后者先推进）。
5. **MySQL 5.7 是否继续承诺**（推荐承诺：现有快照和客户环境还在 5.7）。

确认后从 M1 + M2 开工（这两刀不依赖 PG/DM 实例），再做 M3。

### 17.9 M1 + M2 开工提示词（确认后使用）

```text
在 E:\java\lingxiao 实现多库 M1（方言底座）+ M2（清理业务 SQL 方言点）。
先读 docs/14-multi-database.md §17（施工方案）、§3 / §5（禁止特性）、AGENTS.md；
基线在 1afd2cc 之后、工作区干净，mvn -o test 应为 384 项 / 65 类。

范围：
- 新增 DatabaseVendor / DatabaseDialect / DialectRegistry：
  识别顺序 lx.db.vendor → DatabaseMetaData.getDatabaseProductName() → 不认识启动失败；
- MybatisPlusConfig 的 DbType 改为 dialect.mybatisDbType()（MySQL 行为不变）；
- Flyway：history 表按厂商命名；locations 支持 db/migration/<module>/<vendor>，找不到回落 <module>；
- 清理 4 处 LIMIT：CmsArticleMapper 定时扫描、CmsArticleVersionMapper、CmsPortalContentService、
  I18nPackService，改成 MyBatis-Plus 分页或 dialect.limitOne；
- I18nMissingLogMapper 的 ON DUPLICATE KEY 改成先查后写 + 唯一键冲突重试一次；
- 不改任何迁移脚本，不动业务语义。

硬约束：MySQL 5.7 上现有测试与十套脚本必须全绿；不引新依赖；
新增文案中英双份（若涉及后台可见文案）；迁移脚本本轮不动。

交付：代码 + 单测（方言识别、history 表名、limitOne、upsert 分支，预计 +6~8）+
十套脚本回归 + 文档，commit 不 push。
```

### 17.10 M1 + M2 落地记录（2026-11-30，已完成）

**M1 方言底座**

| 项 | 实现 |
|---|---|
| 厂商识别 | `DatabaseVendor`（mysql/postgresql/dm/kingbase）+ `DatabaseVendors.resolve(config, productName)`；配置 `lx.db.vendor` 优先，认不出**启动失败** |
| MyBatis-Plus | `databaseVendor` Bean 读连接元数据；`PaginationInnerInterceptor` 的 `DbType` 跟着变（MYSQL/POSTGRE_SQL/DM/KINGBASE_ES） |
| Flyway | `ModuleMigrationLocations` 支持 `db/migration/<module>/<vendor>`，存在则优先；**MySQL 永远走模块目录**，已有库 checksum 不受影响 |
| history 表 | MySQL 沿用 `flyway_schema_history`；PG/DM/金仓各用 `flyway_postgresql_history` / `flyway_dm_history` / `flyway_kingbase_history` |

**M2 清理业务 SQL 方言点**

| 原写法 | 改法 |
|---|---|
| `CmsArticleMapper` 定时扫描 `LIMIT #{limit}` | Mapper 接收 `Page`，由 MyBatis-Plus 分页方言处理 |
| `CmsArticleVersionMapper` 取最新哈希 `LIMIT 1` | 改为返回按版本倒序的哈希列表，Service 取第一条（版本数受 `version-keep` 限制） |
| `CmsPortalContentService` `.last("LIMIT 9")` | `selectPage(new Page<>(1, 9), wrapper)` |
| `I18nPackService` 两处 `.last("LIMIT 1")` | 抽 `firstPack()`，`selectPage(1,1)` |
| `I18nMissingLogMapper` 的 `ON DUPLICATE KEY UPDATE` | 改“先查后写 + 唯一键冲突再查一次更新”，三库通用 |

**实测**

```text
mvn -o test          392 项 / 67 类，0 失败（+5 厂商识别、+3 迁移目录）
MySQL 5.7 启动       日志：vendor=mysql，history=flyway_schema_history，locations 与改造前一致
MySQL 5.7 API 冒烟    profile=200、admin 登录成功、示例流程 6 条（登录 + 工作流列表都走通）
回归                 11 套脚本（workflow / form / sign / cms-audit / candidate / return /
                     opinion / mobile / message / urge / delegate）全部 exit 0
```

**踩到的测试适配**

改成分页后，三处单测的 mock 需要跟着变：`CmsPortalContentServiceTest` 补 `selectPage` 桩；
`I18nPackServiceTest` 的 `selectOne` 桩变成 `selectPage`（严格桩会报 unnecessary stubbing）。

**已知限制**

- PG 迁移与实测见 §17.11；达梦脚本与适配见 §17.12（**未实机验证**）。
- 达梦没有实例，相关结论只到静态检查。

### 17.11 M3 PostgreSQL 落地记录（2026-12-01）

**目录改为平行结构**

原计划把 PG 脚本放 `db/migration/<module>/postgresql/`。实测发现 **Flyway 会递归扫描模块目录的子目录**，MySQL 启动时把 PG 的 `V1__` 也扫进来，直接报 “Found more than one migration with version 1”。改为 `db/migration-postgresql/<module>/`：

- MySQL：`db/migration/<module>`（与改造前完全一致，checksum 不受影响）
- PostgreSQL：`db/migration-postgresql/<module>`
- 达梦：`db/migration-dm/<module>`

`ModuleMigrationLocations` 对非 MySQL 厂商**只取平行目录**（存在即用），不会回落混扫。改目录后必须 `clean package`，否则 `target/classes` 里残留的旧目录会被打进 jar 重新触发冲突。

**转换器**

`tools/sql-convert/convert-to-postgres.mjs`：读 `db/migration/<module>/V*.sql`，输出到 `db/migration-postgresql/<module>/`，文件名与版本号不变。规则（含实测补上的）：

| MySQL | PostgreSQL |
|---|---|
| `ENGINE=…` / `DEFAULT CHARSET` / `COLLATE` / 反引号 | 删除 |
| `AUTO_INCREMENT`、`AFTER col`、`USING BTREE` | 删除 |
| `datetime(3)` / `timestamp` 不带精度 | `timestamp(3)` |
| `longtext` / `mediumtext` / `tinytext` / `blob` | `text` / `bytea` |
| `json` | `jsonb` |
| `tinyint(1)`、`tinyint` | `smallint` |
| `bigint unsigned` / `int unsigned` | `bigint` / `integer` |
| 列内 `COMMENT 'x'` | 表建完后统一 `COMMENT ON COLUMN t.c IS 'x'` |
| 表尾 `COMMENT='x'` | `COMMENT ON TABLE t IS 'x'` |
| `NOW(3)` / `CURRENT_TIMESTAMP(3)` | `now()` |
| `IFNULL(a,b)` | `COALESCE(a,b)` |
| `IF(cond,a,b)` | `CASE WHEN cond THEN a ELSE b END` |
| `UUID_SHORT()` | `floor(random() * 1000000000000000)::bigint`（初值即可，语义只要求唯一） |
| `INSERT IGNORE` | `INSERT … ON CONFLICT DO NOTHING` |
| `INSERT … ON DUPLICATE KEY UPDATE` | `INSERT … ON CONFLICT (唯一键) DO UPDATE SET …` |
| `UPDATE t JOIN x ON … SET …` | `UPDATE t SET … FROM x WHERE …` |
| `DELETE t FROM t JOIN x …` | `DELETE FROM t USING x WHERE …` |
| `DROP INDEX idx ON t` | `DROP INDEX idx` |
| `ALTER TABLE … MODIFY COLUMN` | `ALTER TABLE … ALTER COLUMN … TYPE …` |
| `CREATE TABLE` 内的 `KEY` / `UNIQUE KEY` | 拆成表后的 `CREATE INDEX` / 唯一约束 |
| `LIMIT n` | 保留（PG 语法一致） |

转换后自检：脚本内禁止残留 `AUTO_INCREMENT` / `ENGINE=` / `NOW(3)` / 反引号 / `IF(` / `IFNULL(` / `ON DUPLICATE` / `UUID_SHORT`，有残留直接报错退出。

**实测（PG 16.4 Windows 便携版，端口 5433，测完已删除）**

```text
SQL 执行      55 个脚本按版本顺序在空库执行：files=55 OK=55 failed=0
Flyway        迁移到 V55；99 张表（含 30 张 ACT_*）；185 菜单 / 38 参数 / 348 多语言键
应用启动      vendor=postgresql，history=flyway_postgresql_history
API 冒烟      profile=200、admin 登录、示例流程 6 条、示例表单 5 张
端到端        23/23（发起 → 两级审批 → 时间线 → 会签/或签/条件 → CMS 提交审核 → 同意上线）
MySQL 回归    clean package 后 392 项 / 67 类全绿；MySQL 5.7 启动 + 登录 + 流程/表单冒烟通过
```

**遇到的三类问题**

1. **子目录混扫**（见上）：不是 Flyway 配置问题，是“模块目录 + 子目录”本身会被递归。
2. **`target/classes` 残留**：脚本搬家后增量构建仍把旧目录打进 jar，必须 clean。
3. **转换覆盖不到的函数**：`IF()`、`UUID_SHORT()`、`UPDATE … JOIN`、`DROP INDEX … ON` 都是跑 PG 才暴露的，静态审查发现不了；这也是坚持“必须真跑一遍”的原因。

**已知限制**

- 只在 PostgreSQL 16.4 验证，未测 12/13/14/15/17。
- `json→jsonb` 后列内键顺序不保证，代码按 JSON 对象读取，不依赖顺序。
- DM（M4）尚无脚本；金仓不在本期范围。

### 17.12 M4 ���� DM8���ű���������루δʵ����֤��2026-12-01��

��Լ��������**û�� DM ʵ����Ҳû�����κ���������֤**���������ǡ������Ľű� + ��������������롱��
�ĵ���ֿ��ﶼ��д����֧�֡���

**������**

| �� | ���� |
|---|---|
| ת���� | `tools/sql-convert/convert-to-dm.mjs`������ PostgreSQL ���׷־�/ע�ͽ�������������� |
| ģ��Ǩ�� | 55 ���ű� �� `db/migration-dm/<module>/`���汾���� MySQL һһ��Ӧ |
| ����ű� | `deploy/sql/lingxiao-1.4.0-dm.sql`���� V1~V55 ����ƴ�ӣ��� disql ִ�У� |
| ���� | `application-dm.yml`��DM ������`lx.db.vendor=dm`��`spring.flyway.enabled=false` |
| ���� | `com.dameng:DmJdbcDriver18:8.1.3.140`��BOM �ܰ汾��`lx-boot` runtime�� |
| ���� | `ModuleMigrationLocationsVendorTest` ���� DM Ŀ¼���� |

**DM ת�������� PG ��ͬ�Ĳ��֣�**

| MySQL | DM8 |
|---|---|
| `datetime(3)` / `datetime` | `TIMESTAMP(3)` / `TIMESTAMP` |
| `longtext` / `mediumtext` / `text` / `json` | `CLOB` |
| `tinyint` / `tinyint(1)` | `SMALLINT` |
| `NOW(3)` / `CURRENT_TIMESTAMP(3)` | `CURRENT_TIMESTAMP` |
| `IF(cond,a,b)` | `CASE WHEN �� THEN �� ELSE �� END` |
| `IFNULL(a,b)` | `NVL(a,b)` |
| `UUID_SHORT()` | `seq_lx_seed.NEXTVAL`���ű���ͷ�����У� |
| ���� `VALUES (..),(..)` | ��ɶ������� `INSERT`��DM Ĭ�ϰ� Oracle ϰ�ߣ� |
| `INSERT IGNORE` | `INSERT`������ű�����ȫ�¿�һ���԰�װ����ƣ� |
| `UPDATE �� JOIN �� SET �� WHERE` | ����Ӳ�ѯ + `EXISTS` |
| `DELETE a FROM t a JOIN u b ON ��` | `DELETE �� WHERE ROWID IN (SELECT a.ROWID �� JOIN ��)` |
| `ALTER TABLE �� MODIFY COLUMN c def` | `ALTER TABLE �� MODIFY (c def)` |
| `ALTER TABLE �� DROP INDEX i` | `DROP INDEX i` |
| ���� `COMMENT` / ��β `COMMENT=` | `COMMENT ON COLUMN` / `COMMENT ON TABLE` |

`GENERATED ALWAYS AS (��) STORED`��V33 ������Ψһ�������У�**��ԭ������**����DM8 8.1.3 �Ƿ�֧��������
û��ʵ�����飬���Ǳ������ĵ�����գ���Ŀ��汾��֧�֣���Ҫ�ĳɺ��������������ձ�����

**Flyway ��Ӳ����**

Flyway 7.15 Community �� `org/flywaydb/core/internal/database/` ��û���κδ���ʵ�֣������ᱨ
��Unsupported Database: DM DBMS������ˣ�

- `application-dm.yml` ��ʽ�ر� Flyway��
- ������ `deploy/sql/lingxiao-1.4.0-dm.sql`��disql��ִ�У�
- ���ͻ��� Flyway Teams ���ɣ��ɸĻ� `spring.flyway.enabled=true`���ű�Ŀ¼�Ѱ�
  `db/migration-dm/<module>` ׼���ã���**��Ҫ**���ֹ�������ã�������ʷ���Բ��ϣ���

**����ǰ�ᣨд�� `application-dm.yml` ע�ͣ�**

1. ʵ������ʱ `LENGTH_IN_CHAR=1`�����ַ��Ƴ��������� `varchar(32)` �����Ļᳬ����
2. Ŀ���Ϊ�տ⣻�ű����ݵȣ�`INSERT IGNORE` ��������ȥ������
3. Ӧ���˺���Ҫ��Ŀ�� schema �Ľ�������������������Ȩ�ޣ�
4. ����Ĭ�ϰ�δ�����ŵı�ʶ���۳ɴ�д�������� SQL ȫ��Сд�����ţ�����һ�¼��ɡ�

**���������ļ�飨ȫ���Ǿ�̬��� DM ������**

```text
ת��        55 ���ļ���66 �ű� / 84 ������ / 1340 �� INSERT / 1 ������ ���� �� MySQL �����һ��
�������    ENGINE= / CHARSET / ������ / INSERT IGNORE / ON DUPLICATE / NOW( / UUID_SHORT / IF( �ȹ���
��������    84 ����������40 ��Լ���������ⷶΧ�����ظ���DM ������/Լ������ schema ����
����        mvn test 393 �� / 67 ��ȫ�̣�+1 �� DM Ŀ¼��������package �� jar �ں� DM ������ application-dm.yml
MySQL �ع�  5.7 ���� + ��¼ + 6 ��ʾ������ + 5 ��ʾ������ͨ����ȷ����������/���ò�Ӱ��Ĭ�Ͽ⣩
```

**�����嵥���õ� DM ������˳���飩**

| ���� | Ӱ�� | �������� |
|---|---|---|
| ������ `GENERATED �� STORED` ����֧�� | V33 Ǩ��ʧ�� | ��Ϊ����Ψһ������`CREATE UNIQUE INDEX �� ON mem_user (tenant_id, CASE WHEN del_flag='0' THEN username END)` |
| `VARCHAR` ���ֽڼƳ� | ����д�볬�� | ����ʱ `LENGTH_IN_CHAR=1` |
| �մ��� NULL ���壨Oracle ϰ�ߣ� | Ψһ��/Ĭ��ֵ��Ϊ���� | ����ʱ�ص���ֻ��š�����Ϊ�յ���ʷ���� |
| DM �����֣��� `LEVEL` / `TYPE`�� | ����ʧ�� | ������������˫���Ż�����������ȷ�� |
| `DBMS_RANDOM` δʹ�ã�������Ȩ�޿������� | ʾ�����ݲ���ʧ�� | ���� `CREATE SEQUENCE`����ĳɹ̶������� |
| ����ű��ظ�ִ�� | ������ͻ | ֻ�ڿտ�ִ��һ�Σ����������������ű� |
| δ��ʵ����֤ | ���ܶ���ơ�֧�ִ��Ρ� | README / �ĵ�ֻд���ű�������δ��֤�� |

**��֤��ڣ���ʵ����**

```bash
# 1. ���⣨���ַ��Ƴ���
disql SYSDBA/SYSDBA@127.0.0.1:5236 -e "CREATE DATABASE LINGXIAO ... "

# 2. ����
disql SYSDBA/SYSDBA@127.0.0.1:5236 \`deploy/sql/lingxiao-1.4.0-dm.sql\`

# 3. ������application-dm.yml��
java -jar lx-boot/target/lingxiao.jar --spring.profiles.active=dm

# 4. ð�̣���¼ �� ������ 6 ��ʾ������ / 5 ��ʾ������ �� ����һ����ͬ��
```
