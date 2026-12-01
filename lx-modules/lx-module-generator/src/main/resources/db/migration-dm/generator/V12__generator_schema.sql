-- =====================================================================
-- 凌霄 · 代码生成器（v1.0 第十二次迁移）
-- =====================================================================
-- 背景：
--   菜单 22「代码生成」从 v1.0 第一版起就是一个占位页；本轮补上：
--     1. 两张配置表：gen_table / gen_table_column；
--     2. 导入、配置、预览、下载、删除五个按钮权限（2201~2205）；
--     3. 生成物默认作者参数 sys.gen.author；
--     4. 超级管理员授权。
--
-- 设计说明：
--   - 生成器配置表是“工具表”，不是业务表，不参与逻辑删除：
--     删除一条生成配置就物理删除，避免 del_flag 把唯一索引 table_name 顶住；
--   - 不建外键：删配置时由 Service 先删子表再删主表，
--     和 sys_user_role 等关联表的处理方式保持一致；
--   - 按钮权限 ID 沿用“菜单号 * 100 + 序号”：2201~2205；
--   - 生成器只做预览与 ZIP 下载，不向工程目录写文件，
--     因此不需要额外的工作目录白名单表。
--
-- 注意：
--   Flyway 已执行版本不允许改内容；本文件只做新增。
-- =====================================================================

-- 1) 生成配置：表级 -----------------------------------------------------
CREATE TABLE gen_table (
  table_id bigint NOT NULL,
  table_name varchar(200) NOT NULL,
  table_comment varchar(500) DEFAULT NULL,
  class_name varchar(100) NOT NULL,
  module_name varchar(64) NOT NULL,
  business_name varchar(100) NOT NULL,
  function_name varchar(100) NOT NULL,
  function_author varchar(64) DEFAULT NULL,
  gen_type char(1) NOT NULL DEFAULT '0',
  gen_path varchar(255) NOT NULL DEFAULT '/',
  template_group varchar(64) NOT NULL DEFAULT 'default',
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (table_id),
  CONSTRAINT uk_gen_table_name UNIQUE (table_name)
);
COMMENT ON TABLE gen_table IS '代码生成-表配置';
COMMENT ON COLUMN gen_table.table_id IS '生成配置 ID';
COMMENT ON COLUMN gen_table.table_name IS '数据库表名';
COMMENT ON COLUMN gen_table.table_comment IS '表注释（生成物里的功能说明）';
COMMENT ON COLUMN gen_table.class_name IS '实体类名，PascalCase';
COMMENT ON COLUMN gen_table.module_name IS '模块名，决定包名与接口前缀';
COMMENT ON COLUMN gen_table.business_name IS '业务名，camelCase，用于变量 / 权限码';
COMMENT ON COLUMN gen_table.function_name IS '功能名，用于菜单标题与注释';
COMMENT ON COLUMN gen_table.function_author IS '生成物作者';
COMMENT ON COLUMN gen_table.gen_type IS '生成类型：0 单表（v1.0 仅支持）';
COMMENT ON COLUMN gen_table.gen_path IS '前端路由路径';
COMMENT ON COLUMN gen_table.template_group IS '模板组（v1.0 仅 default）';
COMMENT ON COLUMN gen_table.status IS '状态：0 已配置 / 1 待配置（保留）';
COMMENT ON COLUMN gen_table.create_by IS '创建人';
COMMENT ON COLUMN gen_table.create_time IS '创建时间';
COMMENT ON COLUMN gen_table.update_by IS '最后修改人';
COMMENT ON COLUMN gen_table.update_time IS '最后修改时间';

-- 2) 生成配置：字段级 ---------------------------------------------------
CREATE TABLE gen_table_column (
  column_id bigint NOT NULL,
  table_id bigint NOT NULL,
  column_name varchar(200) NOT NULL,
  column_comment varchar(500) DEFAULT NULL,
  column_type varchar(100) NOT NULL,
  java_type varchar(64) NOT NULL,
  java_field varchar(100) NOT NULL,
  is_pk char(1) NOT NULL DEFAULT '0',
  is_increment char(1) NOT NULL DEFAULT '0',
  is_required char(1) NOT NULL DEFAULT '0',
  is_insert char(1) NOT NULL DEFAULT '1',
  is_edit char(1) NOT NULL DEFAULT '1',
  is_list char(1) NOT NULL DEFAULT '1',
  is_query char(1) NOT NULL DEFAULT '0',
  query_type varchar(16) NOT NULL DEFAULT 'EQ',
  html_type varchar(32) NOT NULL DEFAULT 'input',
  dict_type varchar(100) DEFAULT NULL,
  sort int NOT NULL DEFAULT '0',
  PRIMARY KEY (column_id)
);
COMMENT ON TABLE gen_table_column IS '代码生成-字段配置';
COMMENT ON COLUMN gen_table_column.column_id IS '字段配置 ID';
COMMENT ON COLUMN gen_table_column.table_id IS '所属表配置 ID';
COMMENT ON COLUMN gen_table_column.column_name IS '数据库列名';
COMMENT ON COLUMN gen_table_column.column_comment IS '列注释';
COMMENT ON COLUMN gen_table_column.column_type IS '数据库类型（JDBC TYPE_NAME）';
COMMENT ON COLUMN gen_table_column.java_type IS 'Java 类型';
COMMENT ON COLUMN gen_table_column.java_field IS 'Java 字段名，camelCase';
COMMENT ON COLUMN gen_table_column.is_pk IS '是否主键：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.is_increment IS '是否自增：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.is_required IS '是否必填：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.is_insert IS '是否出现在新增表单：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.is_edit IS '是否出现在编辑表单：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.is_list IS '是否出现在列表：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.is_query IS '是否作为查询条件：0 否 / 1 是';
COMMENT ON COLUMN gen_table_column.query_type IS '查询方式：EQ / LIKE / GT / GE / LT / LE';
COMMENT ON COLUMN gen_table_column.html_type IS '表单控件：input/textarea/select/radio/checkbox/datetime/upload/editor';
COMMENT ON COLUMN gen_table_column.dict_type IS '字典类型；非空时前端用 DictSelect / DictTag';
COMMENT ON COLUMN gen_table_column.sort IS '排序号，越小越靠前';

-- 3) 生成物作者参数 -----------------------------------------------------
-- 每个内置参数都必须有人读：CodeGenService 在未显式指定作者时读取该键。
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) VALUES (6, '代码生成作者', 'sys.gen.author', 'lingxiao', 'Y', 'text', NULL, CURRENT_TIMESTAMP, '0', 0, '代码生成物头部注释里的作者；导入表时写入 gen_table.function_author');

-- 4) 代码生成按钮权限 ---------------------------------------------------
-- 菜单 22 已有 list 权限 platform:tool:gen:list，这里只补写操作 / 预览 / 下载。
-- 预览和下载都会把整张表的字段与生成代码暴露出来，必须单独授权。
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2201, 'tool:gen:import', 22, '导入表', 'F', NULL, NULL, 'platform:tool:gen:import', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2202, 'tool:gen:edit', 22, '配置表', 'F', NULL, NULL, 'platform:tool:gen:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2203, 'tool:gen:remove', 22, '删除配置', 'F', NULL, NULL, 'platform:tool:gen:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2204, 'tool:gen:preview', 22, '预览代码', 'F', NULL, NULL, 'platform:tool:gen:preview', NULL, 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2205, 'tool:gen:download',22, '下载代码', 'F', NULL, NULL, 'platform:tool:gen:download', NULL, 5, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 5) 超级管理员授权 -----------------------------------------------------
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.perms IN ( 'platform:tool:gen:import', 'platform:tool:gen:edit', 'platform:tool:gen:remove', 'platform:tool:gen:preview', 'platform:tool:gen:download' ) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

CREATE INDEX idx_gen_column_table ON gen_table_column (table_id);
