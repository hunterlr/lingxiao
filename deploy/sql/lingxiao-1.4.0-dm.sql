-- 凌霄 1.4.0 达梦 DM8 整库脚本（由 tools/sql-convert/convert-to-dm.mjs 生成）
--
-- 用法：disql SYSDBA/SYSDBA@127.0.0.1:5236 `deploy/sql/lingxiao-1.4.0-dm.sql`
-- 前提：
--   1. 库按“按字符计长”创建（LENGTH_IN_CHAR=1），否则中文可能超出 varchar 长度；
--   2. 在全新库执行，脚本按一次性安装设计（已去掉 INSERT IGNORE 的幂等语义）；
--   3. 执行完后不要再让 Flyway 跑同一套迁移（Flyway 7 Community 不支持 DM）。
--
-- 注意：DM8 未经实机验证，详见 docs/14 §17.12。
-- ===== V1 system / V1__system_schema.sql =====
-- 示例数据里的 UUID_SHORT() 在 DM 用序列替代
CREATE SEQUENCE seq_lx_seed START WITH 900000000000000000 INCREMENT BY 1;

-- =====================================================================
-- 凌霄 · 系统模块表结构（v1.0）
-- =====================================================================
-- 约定：
--   1. 平台后台域，全部不带 tenant_id；
--   2. 主键 bigint，由应用侧雪花算法生成，不用 auto_increment；
--   3. 审计四字段 + del_flag + version；
--   4. 不使用外键，跨表一致性由应用层保证；
--   5. 时间统一 datetime(3)，避免秒级精度丢失。
-- =====================================================================

CREATE TABLE sys_dept (
  dept_id bigint NOT NULL,
  parent_id bigint NOT NULL DEFAULT 0,
  dept_name varchar(64) NOT NULL,
  order_num int NOT NULL DEFAULT 0,
  leader varchar(64) DEFAULT NULL,
  phone varchar(32) DEFAULT NULL,
  email varchar(128) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (dept_id)
);
COMMENT ON TABLE sys_dept IS '部门';
COMMENT ON COLUMN sys_dept.status IS '0正常 1停用';
COMMENT ON COLUMN sys_dept.del_flag IS '0存在 1删除';

CREATE TABLE sys_dept_closure (
  ancestor_id bigint NOT NULL,
  descendant_id bigint NOT NULL,
  depth int NOT NULL DEFAULT 0,
  PRIMARY KEY (ancestor_id, descendant_id)
);
COMMENT ON TABLE sys_dept_closure IS '部门闭包表：替代 find_in_set';

CREATE TABLE sys_post (
  post_id bigint NOT NULL,
  post_code varchar(64) NOT NULL,
  post_name varchar(64) NOT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (post_id),
  CONSTRAINT uk_post_code UNIQUE (post_code)
);
COMMENT ON TABLE sys_post IS '岗位';

CREATE TABLE sys_user (
  user_id bigint NOT NULL,
  dept_id bigint DEFAULT NULL,
  username varchar(64) NOT NULL,
  nickname varchar(64) DEFAULT NULL,
  password varchar(100) DEFAULT NULL,
  email varchar(128) DEFAULT NULL,
  phone varchar(32) DEFAULT NULL,
  sex char(1) DEFAULT '2',
  avatar varchar(255) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  login_ip varchar(64) DEFAULT NULL,
  login_time TIMESTAMP(3) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (user_id),
  CONSTRAINT uk_user_username UNIQUE (username)
);
COMMENT ON TABLE sys_user IS '后台用户';
COMMENT ON COLUMN sys_user.password IS 'BCrypt 哈希';
COMMENT ON COLUMN sys_user.sex IS '0男 1女 2未知';
COMMENT ON COLUMN sys_user.status IS '0正常 1停用';

CREATE TABLE sys_user_post (
  user_id bigint NOT NULL,
  post_id bigint NOT NULL,
  PRIMARY KEY (user_id, post_id)
);
COMMENT ON TABLE sys_user_post IS '用户-岗位';

CREATE TABLE sys_role (
  role_id bigint NOT NULL,
  role_key varchar(64) NOT NULL,
  role_name varchar(64) NOT NULL,
  sort int NOT NULL DEFAULT 0,
  data_scope char(1) NOT NULL DEFAULT '1',
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (role_id),
  CONSTRAINT uk_role_key UNIQUE (role_key)
);
COMMENT ON TABLE sys_role IS '角色';
COMMENT ON COLUMN sys_role.data_scope IS '1全部 2自定义 3本部门 4本部门及以下 5仅本人';

CREATE TABLE sys_user_role (
  user_id bigint NOT NULL,
  role_id bigint NOT NULL,
  PRIMARY KEY (user_id, role_id)
);
COMMENT ON TABLE sys_user_role IS '用户-角色';

CREATE TABLE sys_menu (
  menu_id bigint NOT NULL,
  menu_key varchar(128) NOT NULL,
  parent_id bigint NOT NULL DEFAULT 0,
  menu_name varchar(64) NOT NULL,
  menu_type char(1) NOT NULL,
  path varchar(255) DEFAULT NULL,
  component varchar(255) DEFAULT NULL,
  perms varchar(128) DEFAULT NULL,
  icon varchar(64) DEFAULT NULL,
  order_num int NOT NULL DEFAULT 0,
  visible char(1) NOT NULL DEFAULT '0',
  status char(1) NOT NULL DEFAULT '0',
  module_code varchar(32) NOT NULL DEFAULT 'system',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (menu_id),
  CONSTRAINT uk_menu_key UNIQUE (menu_key)
);
COMMENT ON TABLE sys_menu IS '菜单与权限';
COMMENT ON COLUMN sys_menu.menu_key IS '稳定键，菜单 SQL 幂等导入用';
COMMENT ON COLUMN sys_menu.menu_type IS 'M目录 C菜单 F按钮';
COMMENT ON COLUMN sys_menu.visible IS '0显示 1隐藏';

CREATE TABLE sys_role_menu (
  role_id bigint NOT NULL,
  menu_id bigint NOT NULL,
  PRIMARY KEY (role_id, menu_id)
);
COMMENT ON TABLE sys_role_menu IS '角色-菜单';

CREATE TABLE sys_dict_type (
  dict_id bigint NOT NULL,
  dict_name varchar(100) NOT NULL,
  dict_type varchar(100) NOT NULL,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (dict_id),
  CONSTRAINT uk_dict_type UNIQUE (dict_type)
);
COMMENT ON TABLE sys_dict_type IS '字典类型';

CREATE TABLE sys_dict_data (
  dict_code bigint NOT NULL,
  dict_sort int NOT NULL DEFAULT 0,
  dict_label varchar(100) NOT NULL,
  dict_value varchar(100) NOT NULL,
  dict_type varchar(100) NOT NULL,
  css_class varchar(100) DEFAULT NULL,
  list_class varchar(100) DEFAULT NULL,
  is_default char(1) NOT NULL DEFAULT 'N',
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (dict_code)
);
COMMENT ON TABLE sys_dict_data IS '字典数据';

CREATE TABLE sys_config (
  config_id bigint NOT NULL,
  config_name varchar(100) NOT NULL,
  config_key varchar(100) NOT NULL,
  config_value varchar(500) NOT NULL,
  config_type char(1) NOT NULL DEFAULT 'N',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (config_id),
  CONSTRAINT uk_config_key UNIQUE (config_key)
);
COMMENT ON TABLE sys_config IS '系统参数';
COMMENT ON COLUMN sys_config.config_type IS 'Y内置 N普通';

CREATE TABLE sys_notice (
  notice_id bigint NOT NULL,
  notice_title varchar(200) NOT NULL,
  notice_type char(1) NOT NULL DEFAULT '1',
  notice_content CLOB,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (notice_id)
);
COMMENT ON TABLE sys_notice IS '公告';
COMMENT ON COLUMN sys_notice.notice_type IS '1通知 2公告';

CREATE TABLE sys_login_log (
  info_id bigint NOT NULL,
  username varchar(64) DEFAULT NULL,
  ip varchar(64) DEFAULT NULL,
  browser varchar(200) DEFAULT NULL,
  os varchar(100) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  msg varchar(500) DEFAULT NULL,
  login_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (info_id)
);
COMMENT ON TABLE sys_login_log IS '登录日志';
COMMENT ON COLUMN sys_login_log.status IS '0成功 1失败';

CREATE TABLE sys_oper_log (
  oper_id bigint NOT NULL,
  title varchar(100) DEFAULT NULL,
  business_type int NOT NULL DEFAULT 0,
  method varchar(255) DEFAULT NULL,
  request_method varchar(16) DEFAULT NULL,
  oper_name varchar(64) DEFAULT NULL,
  dept_name varchar(64) DEFAULT NULL,
  oper_url varchar(500) DEFAULT NULL,
  oper_ip varchar(64) DEFAULT NULL,
  oper_param CLOB,
  json_result CLOB,
  status char(1) NOT NULL DEFAULT '0',
  error_msg CLOB,
  oper_time TIMESTAMP(3) NOT NULL,
  cost_time bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (oper_id)
);
COMMENT ON TABLE sys_oper_log IS '操作日志';
COMMENT ON COLUMN sys_oper_log.status IS '0成功 1失败';

CREATE TABLE sys_job (
  job_id bigint NOT NULL,
  job_name varchar(64) NOT NULL,
  job_group varchar(64) NOT NULL DEFAULT 'DEFAULT',
  invoke_target varchar(500) NOT NULL,
  cron_expression varchar(255) NOT NULL,
  misfire_policy char(1) NOT NULL DEFAULT '3',
  concurrent char(1) NOT NULL DEFAULT '1',
  status char(1) NOT NULL DEFAULT '1',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (job_id)
);
COMMENT ON TABLE sys_job IS '定时任务';
COMMENT ON COLUMN sys_job.misfire_policy IS '1立即 2执行一次 3放弃';
COMMENT ON COLUMN sys_job.concurrent IS '0允许 1禁止';
COMMENT ON COLUMN sys_job.status IS '0正常 1暂停';

CREATE TABLE sys_job_log (
  job_log_id bigint NOT NULL,
  job_name varchar(64) DEFAULT NULL,
  job_group varchar(64) DEFAULT NULL,
  invoke_target varchar(500) DEFAULT NULL,
  job_message varchar(1000) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  exception_info CLOB,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (job_log_id)
);
COMMENT ON TABLE sys_job_log IS '定时任务日志';
COMMENT ON COLUMN sys_job_log.status IS '0成功 1失败';

CREATE INDEX idx_dept_parent ON sys_dept (parent_id);
CREATE INDEX idx_dept_closure_desc ON sys_dept_closure (descendant_id);
CREATE INDEX idx_user_dept ON sys_user (dept_id);
CREATE INDEX idx_user_role_role ON sys_user_role (role_id);
CREATE INDEX idx_menu_parent ON sys_menu (parent_id);
CREATE INDEX idx_menu_module ON sys_menu (module_code);
CREATE INDEX idx_role_menu_menu ON sys_role_menu (menu_id);
CREATE INDEX idx_dict_data_type ON sys_dict_data (dict_type);
CREATE INDEX idx_login_log_time ON sys_login_log (login_time);
CREATE INDEX idx_login_log_user ON sys_login_log (username);
CREATE INDEX idx_oper_log_time ON sys_oper_log (oper_time);
CREATE INDEX idx_oper_log_user ON sys_oper_log (oper_name);
CREATE INDEX idx_job_group ON sys_job (job_group);
CREATE INDEX idx_job_log_time ON sys_job_log (create_time);

-- ===== V2 system / V2__system_seed.sql =====
-- =====================================================================
-- 凌霄 · 系统模块初始化数据（v1.0）
-- =====================================================================
-- 默认账号：admin / admin123
-- 生产部署后第一件事：改密码、删演示公告、检查系统参数。
-- 密码为 BCrypt 哈希，禁止在 SQL 里存明文。
-- =====================================================================

INSERT INTO sys_dept (dept_id, parent_id, dept_name, order_num, leader, phone, email, status, create_time, del_flag, version) VALUES (1, 0, '凌霄科技', 1, '管理员', '13800000000', 'admin@lingxiao.local', '0', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_dept_closure (ancestor_id, descendant_id, depth) VALUES (1, 1, 0);

INSERT INTO sys_post (post_id, post_code, post_name, sort, status, create_time, del_flag, version) VALUES (1, 'ceo', '总经理', 1, '0', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_user (user_id, dept_id, username, nickname, password, email, phone, sex, status, create_time, del_flag, version, remark) VALUES (1, 1, 'admin', '超级管理员', '$2a$10$cdvtHgM0Bd4t.3y5UibkPO4cJEZoxqyxASm/B6KkqX7mwga6/avu6', 'admin@lingxiao.local', '13800000000', '2', '0', CURRENT_TIMESTAMP, '0', 0, '系统内置超级管理员');

INSERT INTO sys_user_post (user_id, post_id) VALUES (1, 1);

INSERT INTO sys_role (role_id, role_key, role_name, sort, data_scope, status, create_time, del_flag, version, remark) VALUES (1, 'admin', '超级管理员', 1, '1', '0', CURRENT_TIMESTAMP, '0', 0, '拥有全部权限');

INSERT INTO sys_user_role (user_id, role_id) VALUES (1, 1);

-- 目录
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1, 'system', 0, '系统管理', 'M', '/system', NULL, NULL, 'setting', 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2, 'monitor', 0, '系统监控', 'M', '/monitor', NULL, NULL, 'monitor', 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3, 'tool', 0, '系统工具', 'M', '/tool', NULL, NULL, 'tool', 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (4, 'profile', 0, '个人中心', 'C', '/profile', 'profile/index', 'platform:profile:view', 'user', 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 系统管理
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5, 'system:user', 1, '用户管理', 'C', '/system/user', 'system/user/index', 'platform:system:user:list', 'user', 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (6, 'system:role', 1, '角色管理', 'C', '/system/role', 'system/role/index', 'platform:system:role:list', 'peoples', 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (7, 'system:menu', 1, '菜单管理', 'C', '/system/menu', 'system/menu/index', 'platform:system:menu:list', 'tree-table', 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (8, 'system:dept', 1, '部门管理', 'C', '/system/dept', 'system/dept/index', 'platform:system:dept:list', 'tree', 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (9, 'system:post', 1, '岗位管理', 'C', '/system/post', 'system/post/index', 'platform:system:post:list', 'post', 5, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (10, 'system:dict', 1, '字典管理', 'C', '/system/dict', 'system/dict/index', 'platform:system:dict:list', 'dict', 6, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (11, 'system:config', 1, '参数设置', 'C', '/system/config', 'system/config/index', 'platform:system:config:list', 'edit', 7, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (12, 'system:notice', 1, '公告管理', 'C', '/system/notice', 'system/notice/index', 'platform:system:notice:list', 'message', 8, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 系统监控
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (13, 'monitor:online', 2, '在线用户', 'C', '/monitor/online', 'monitor/online/index', 'platform:monitor:online:list', 'online', 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (14, 'monitor:login-log', 2, '登录日志', 'C', '/monitor/login-log', 'monitor/loginlog/index', 'platform:monitor:loginlog:list', 'logininfor', 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (15, 'monitor:oper-log', 2, '操作日志', 'C', '/monitor/oper-log', 'monitor/operlog/index', 'platform:monitor:operlog:list', 'form', 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (16, 'monitor:server', 2, '服务监控', 'C', '/monitor/server', 'monitor/server/index', 'platform:monitor:server:list', 'server', 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (17, 'monitor:cache', 2, '缓存监控', 'C', '/monitor/cache', 'monitor/cache/index', 'platform:monitor:cache:list', 'redis', 5, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 系统工具
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (18, 'tool:file', 3, '文件中心', 'C', '/tool/file', 'tool/file/index', 'platform:file:list', 'upload', 1, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (19, 'tool:file-library', 3, '文件库', 'C', '/tool/file-library', 'tool/file/library', 'platform:file:library:list', 'picture', 2, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (20, 'tool:image', 3, '图片处理', 'C', '/tool/image', 'tool/file/image', 'platform:file:image:list', 'crop', 3, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (21, 'tool:job', 3, '定时任务', 'C', '/tool/job', 'tool/job/index', 'platform:monitor:job:list', 'time-range', 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (22, 'tool:gen', 3, '代码生成', 'C', '/tool/gen', 'tool/gen/index', 'platform:tool:gen:list', 'code', 5, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (23, 'tool:api-doc', 3, '接口文档', 'C', '/tool/api-doc', 'tool/apidoc/index', 'platform:tool:apidoc:list', 'documentation', 6, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 超级管理员拥有全部菜单
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, menu_id FROM sys_menu;

-- 字典
INSERT INTO sys_dict_type (dict_id, dict_name, dict_type, status, create_time, del_flag, version, remark) VALUES (1, '系统开关', 'sys_common_status', '0', CURRENT_TIMESTAMP, '0', 0, '0正常 1停用');
INSERT INTO sys_dict_type (dict_id, dict_name, dict_type, status, create_time, del_flag, version, remark) VALUES (2, '用户性别', 'sys_user_sex', '0', CURRENT_TIMESTAMP, '0', 0, '0男 1女 2未知');
INSERT INTO sys_dict_type (dict_id, dict_name, dict_type, status, create_time, del_flag, version, remark) VALUES (3, '是否', 'sys_yes_no', '0', CURRENT_TIMESTAMP, '0', 0, 'Y是 N否');

INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (1, 1, '正常', '0', 'sys_common_status', NULL, 'primary', 'Y', '0', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (2, 2, '停用', '1', 'sys_common_status', NULL, 'danger', 'N', '0', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (3, 1, '男', '0', 'sys_user_sex', NULL, NULL, 'Y', '0', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (4, 2, '女', '1', 'sys_user_sex', NULL, NULL, 'N', '0', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (5, 3, '未知', '2', 'sys_user_sex', NULL, 'info', 'N', '0', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (6, 1, '是', 'Y', 'sys_yes_no', NULL, 'primary', 'Y', '0', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_dict_data (dict_code, dict_sort, dict_label, dict_value, dict_type, css_class, list_class, is_default, status, create_time, del_flag, version) VALUES (7, 2, '否', 'N', 'sys_yes_no', NULL, 'danger', 'N', '0', CURRENT_TIMESTAMP, '0', 0);

-- 系统参数
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, create_time, del_flag, version, remark) VALUES (1, '登录验证码开关', 'sys.account.captchaEnabled', 'true', 'Y', CURRENT_TIMESTAMP, '0', 0, 'true 开启 / false 关闭');
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, create_time, del_flag, version, remark) VALUES (2, '日志保留天数', 'sys.log.keepDays', '180', 'Y', CURRENT_TIMESTAMP, '0', 0, '超过天数的日志由定时任务清理');
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, create_time, del_flag, version, remark) VALUES (3, '单文件上传上限', 'sys.file.uploadMaxMb', '10', 'Y', CURRENT_TIMESTAMP, '0', 0, '单位 MB');

-- 演示公告
INSERT INTO sys_notice (notice_id, notice_title, notice_type, notice_content, status, create_time, del_flag, version, remark) VALUES (1, '凌霄后台基座已启动', '2', '<p>欢迎使用凌霄后台基座。默认账号 <b>admin</b>，首次登录后请立即修改密码。</p>', '0', CURRENT_TIMESTAMP, '0', 0, '初始化演示数据');

-- 演示定时任务（默认暂停，避免误执行）
INSERT INTO sys_job (job_id, job_name, job_group, invoke_target, cron_expression, misfire_policy, concurrent, status, create_time, del_flag, version, remark) VALUES (1, '清理过期日志', 'SYSTEM', 'logCleanTask.clean', '0 0 2 * * ?', '3', '1', '1', CURRENT_TIMESTAMP, '0', 0, '演示任务，默认暂停');

-- ===== V3 file / V3__file_schema.sql =====
-- =====================================================================
-- 凌霄 · 文件模块表结构（v1.0）
-- =====================================================================
-- 平台后台域，不带 tenant_id。
-- 三个名字分离：
--   original_name 上传原始名，不可改
--   display_name  展示名，可改
--   file_name     存储名 UUID，不可改
-- =====================================================================

CREATE TABLE sys_file (
  file_id bigint NOT NULL,
  group_id bigint DEFAULT NULL,
  storage varchar(32) NOT NULL DEFAULT 'local',
  bucket varchar(128) DEFAULT NULL,
  path varchar(500) NOT NULL,
  url varchar(1000) NOT NULL,
  original_name varchar(255) NOT NULL,
  display_name varchar(255) DEFAULT NULL,
  file_name varchar(255) NOT NULL,
  ext varchar(32) DEFAULT NULL,
  mime varchar(128) DEFAULT NULL,
  size bigint NOT NULL DEFAULT 0,
  hash char(64) DEFAULT NULL,
  width int DEFAULT NULL,
  height int DEFAULT NULL,
  duration int DEFAULT NULL,
  thumb_path varchar(500) DEFAULT NULL,
  biz_type varchar(64) DEFAULT NULL,
  remark varchar(500) DEFAULT NULL,
  ref_count int NOT NULL DEFAULT 0,
  derived_from bigint DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  uploader_id bigint DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (file_id)
);
COMMENT ON TABLE sys_file IS '文件主表';
COMMENT ON COLUMN sys_file.storage IS 'local/minio/oss/cos/s3';
COMMENT ON COLUMN sys_file.path IS '相对存储路径';
COMMENT ON COLUMN sys_file.url IS '访问地址';
COMMENT ON COLUMN sys_file.original_name IS '上传原始名，不可改';
COMMENT ON COLUMN sys_file.display_name IS '当前展示名，可改；空则回退 original_name';
COMMENT ON COLUMN sys_file.file_name IS '存储名 UUID，不可改';
COMMENT ON COLUMN sys_file.hash IS 'SHA-256';
COMMENT ON COLUMN sys_file.duration IS '视频秒数';
COMMENT ON COLUMN sys_file.thumb_path IS '缩略图路径';
COMMENT ON COLUMN sys_file.biz_type IS '业务场景';
COMMENT ON COLUMN sys_file.remark IS '人可读描述';
COMMENT ON COLUMN sys_file.derived_from IS '衍生来源 file_id';

CREATE TABLE sys_file_name_log (
  id bigint NOT NULL,
  file_id bigint NOT NULL,
  old_name varchar(255) NOT NULL,
  new_name varchar(255) NOT NULL,
  operator_id bigint DEFAULT NULL,
  operator_name varchar(64) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (id)
);
COMMENT ON TABLE sys_file_name_log IS '文件改名历史';

CREATE INDEX idx_file_hash ON sys_file (hash);
CREATE INDEX idx_file_biz ON sys_file (biz_type);
CREATE INDEX idx_file_uploader ON sys_file (uploader_id);
CREATE INDEX idx_file_time ON sys_file (create_time);
CREATE INDEX idx_file_name_log ON sys_file_name_log (file_id, create_time);

-- ===== V4 system / V4__system_button_perms.sql =====
-- =====================================================================
-- 凌霄 · 系统模块按钮权限（v1.0 第五次迁移）
-- =====================================================================
-- 背景：
--   V2 只种了 8 个「列表」权限（platform:system:*:list），
--   后台 CRUD 接口新增 / 修改 / 删除 / 重置密码没有对应权限码，
--   权限切面会一律拒绝，导致除超管外无人能操作。
--
-- 设计：
--   menu_type = 'F'，不进侧边栏，只提供 perms 码；
--   parent_id 指向对应菜单，角色授权树里挂在菜单下方，取消父级即可整体收回；
--   ID 段按菜单分块（1xx 用户、2xx 角色 …），留出空位便于以后插入。
--
-- 注意：
--   本文件只新增数据，不修改 V2；Flyway 已执行过的版本不允许改内容。
-- =====================================================================

-- 用户管理（菜单 5）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (101, 'system:user:add', 5, '用户新增', 'F', NULL, NULL, 'platform:system:user:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (102, 'system:user:edit', 5, '用户修改', 'F', NULL, NULL, 'platform:system:user:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (103, 'system:user:remove', 5, '用户删除', 'F', NULL, NULL, 'platform:system:user:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (104, 'system:user:resetPwd', 5, '重置密码', 'F', NULL, NULL, 'platform:system:user:resetPwd', NULL, 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 角色管理（菜单 6）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (201, 'system:role:add', 6, '角色新增', 'F', NULL, NULL, 'platform:system:role:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (202, 'system:role:edit', 6, '角色修改', 'F', NULL, NULL, 'platform:system:role:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (203, 'system:role:remove', 6, '角色删除', 'F', NULL, NULL, 'platform:system:role:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 菜单管理（菜单 7）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (301, 'system:menu:add', 7, '菜单新增', 'F', NULL, NULL, 'platform:system:menu:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (302, 'system:menu:edit', 7, '菜单修改', 'F', NULL, NULL, 'platform:system:menu:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (303, 'system:menu:remove', 7, '菜单删除', 'F', NULL, NULL, 'platform:system:menu:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 部门管理（菜单 8）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (401, 'system:dept:add', 8, '部门新增', 'F', NULL, NULL, 'platform:system:dept:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (402, 'system:dept:edit', 8, '部门修改', 'F', NULL, NULL, 'platform:system:dept:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (403, 'system:dept:remove', 8, '部门删除', 'F', NULL, NULL, 'platform:system:dept:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 岗位管理（菜单 9）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (501, 'system:post:add', 9, '岗位新增', 'F', NULL, NULL, 'platform:system:post:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (502, 'system:post:edit', 9, '岗位修改', 'F', NULL, NULL, 'platform:system:post:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (503, 'system:post:remove', 9, '岗位删除', 'F', NULL, NULL, 'platform:system:post:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 字典管理（菜单 10）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (601, 'system:dict:add', 10, '字典新增', 'F', NULL, NULL, 'platform:system:dict:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (602, 'system:dict:edit', 10, '字典修改', 'F', NULL, NULL, 'platform:system:dict:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (603, 'system:dict:remove', 10, '字典删除', 'F', NULL, NULL, 'platform:system:dict:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 参数设置（菜单 11）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (701, 'system:config:add', 11, '参数新增', 'F', NULL, NULL, 'platform:system:config:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (702, 'system:config:edit', 11, '参数修改', 'F', NULL, NULL, 'platform:system:config:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (703, 'system:config:remove', 11, '参数删除', 'F', NULL, NULL, 'platform:system:config:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 公告管理（菜单 12）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (801, 'system:notice:add', 12, '公告新增', 'F', NULL, NULL, 'platform:system:notice:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (802, 'system:notice:edit', 12, '公告修改', 'F', NULL, NULL, 'platform:system:notice:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (803, 'system:notice:remove', 12, '公告删除', 'F', NULL, NULL, 'platform:system:notice:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 超级管理员补授新增按钮。
-- 用 NOT EXISTS 而不是 INSERT IGNORE / ON DUPLICATE KEY：前者是标准 SQL，
-- 后续迁 PostgreSQL / 达梦 / 金仓时不用改。
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V5 system / V5__system_editor_setting.sql =====
-- =====================================================================
-- 凌霄 · 富文本编辑器默认引擎（v1.0 第六次迁移）
-- =====================================================================
-- 背景：
--   后台有两套富文本引擎可用：
--     1) wangEditor Next（默认，轻量）
--     2) UEditor Plus（备用，Word 粘贴 / 表格更强）
--   两个引擎的前端切换是“本机偏好”，平台级默认值放参数表，
--   这样运营可以在「参数设置」里统一调整，不用重新发版。
--
-- 设计：
--   config_type = 'Y'（内置）：允许改值，不允许改键名、不允许删除；
--   前端读的是 /api/admin/system/config/public/value 白名单接口，
--   因为公告管理员不一定有 config:list 权限。
--
-- 取值：
--   wangeditor-next | ueditor-plus（非法值前端会回落到构建默认值）
-- =====================================================================

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, create_time, del_flag, version, remark) VALUES (4, '富文本编辑器', 'sys.editor.type', 'wangeditor-next', 'Y', CURRENT_TIMESTAMP, '0', 0, 'wangeditor-next / ueditor-plus；用户可在编辑器内临时切换，本参数是平台默认值');

-- ===== V6 system / V6__file_button_perms.sql =====
-- =====================================================================
-- 凌霄 · 文件模块按钮权限（v1.0 第六次迁移）
-- =====================================================================
-- 背景：
--   V2/V4 只给系统管理模块配了权限码。文件接口（/api/admin/file/**）
--   此前只校验登录，任何后台账号都能列文件、改名 —— 权限联调时发现。
-- 设计：
--   F 类型按钮，挂在「文件中心」（menu_id=18）下，不进侧边栏；
--   上传 / 改名分开授权，便于“只能传不能管”的角色。
-- 权限码：
--   platform:file:upload  上传（编辑器插图也走这个接口）
--   platform:file:rename  改名（会写 sys_file_name_log，属管理动作）
--   platform:file:list    列表 / 详情 / 改名历史（沿用 V2 的菜单权限码）
-- 注意：
--   文件库（menu_id=19）页面用的是 platform:file:library:list，
--   但它调用的 /file/list 仍需要 platform:file:list，授权时两个都要给。
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1801, 'file:upload', 18, '文件上传', 'F', NULL, NULL, 'platform:file:upload', NULL, 1, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1802, 'file:rename', 18, '文件改名', 'F', NULL, NULL, 'platform:file:rename', NULL, 2, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);

-- 超级管理员已通过 *:*:* 放行，这里只补角色-菜单关系，保证授权树里能看到
-- （超管角色的 sys_role_menu 是权限树的“全选”展示依据）。
-- 用 NOT EXISTS 而不是 INSERT IGNORE，保持多数据库可移植。
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (1801, 1802) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V7 system / V7__remove_duplicate_file_menus.sql =====
-- =====================================================================
-- 凌霄 · 去掉重复 / 错位菜单（v1.0 第七次迁移）
-- =====================================================================
-- 背景：
--   1) 「文件库」(menu_id=19) 与「文件中心」(menu_id=18) 用的是同一个
--      FileLibrary 组件、同一套接口，连上传按钮都一模一样，属于重复入口；
--   2) 「图片处理」(menu_id=20) 被放成了独立栏目，但裁剪 / 水印 / 缩略图
--      本质是“上传图片时的处理”，按 docs/09-media.md 的规划属于 P5-M1，
--      会以“上传参数 + 参数设置里的水印开关”落地，不是一个后台页面。
--
-- 做法：
--   删除这两个菜单及其角色授权关系。V2 是已执行过的迁移，不能改；
--   新环境会先按 V2 建出来，再在这里删掉，结果一致。
--
-- 以后真要做“素材库 / 引用管理”时，再以独立功能（选择器 + 引用统计）
-- 重新建菜单，不要复用“文件库”这个名字，避免又变成一个重复入口。
-- =====================================================================

DELETE FROM sys_role_menu WHERE menu_id IN (19, 20);

DELETE FROM sys_menu WHERE menu_id IN (19, 20);

-- ===== V8 system / V8__monitor_log_perms.sql =====
-- =====================================================================
-- 凌霄 · 监控日志按钮权限（v1.0 第八次迁移）
-- =====================================================================
-- 背景：
--   V2 已种入菜单 14（登录日志）/ 15（操作日志）及其 list 权限码，
--   本轮把日志落库、查询、清空做完整，清空属于不可逆的危险操作，
--   必须与列表权限分开授权，否则“能看日志”的人就能顺手清空审计数据。
--
-- 设计：
--   menu_type = 'F'，不进侧边栏，只提供 perms 码；
--   parent_id 指向对应菜单，角色授权树里挂在菜单下方，取消父级即可整体收回；
--   ID 段沿用 V4 的“菜单号 * 100 + 序号”规则：1401 / 1501。
--
-- 注意：
--   本文件只新增数据，不修改 V2 / V4；Flyway 已执行过的版本不允许改内容。
--   授权用 NOT EXISTS 而不是 INSERT IGNORE，保持标准 SQL，
--   后续切 PostgreSQL / 达梦 / 金仓时不用改。
-- =====================================================================

-- 登录日志（菜单 14）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1401, 'monitor:login-log:clean', 14, '清空日志', 'F', NULL, NULL, 'platform:monitor:loginlog:clean', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 操作日志（菜单 15）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1501, 'monitor:oper-log:clean', 15, '清空日志', 'F', NULL, NULL, 'platform:monitor:operlog:clean', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 超级管理员补授新增按钮
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V9 system / V9__system_config_control.sql =====
-- =====================================================================
-- 凌霄 — 参数控件类型与选项（v1.0 第十轮）
-- =====================================================================
-- 背景：
--   sys_config 原来只有 config_type（Y 内置 / N 普通），前端无法判断
--   某个参数该用文本框、数字框、开关还是下拉，只能一律渲染成 input。
--   本轮把“怎么编辑”变成数据的一部分，前端按 control_type 渲染。
--
-- 新增两列：
--   control_type   控件类型：text / number / switch / select
--   config_options 控件选项，格式约定（后端 SysConfigService 负责校验）：
--     select  value:label,value:label   值:显示名，逗号 / 换行分隔
--     number  min:max                   整数范围，可只写一侧，如 1:3650
--     switch  onValue:offValue          默认 true:false
--     text    忽略
--
-- 约定：
--   1. 控件类型与选项是“编辑体验”，不是安全边界；后端仍会校验值是否合法；
--   2. 内置参数（config_type='Y'）的 control_type / config_options 同样锁定，
--      只允许改值，避免把开关参数改成文本框导致值不可解析；
--   3. 新增参数默认 text，与旧数据保持一致。
-- =====================================================================

ALTER TABLE sys_config ADD (control_type varchar(20) NOT NULL DEFAULT 'CLOB');
COMMENT ON COLUMN sys_config.control_type IS '控件类型 text/number/switch/select';
ALTER TABLE sys_config ADD (config_options varchar(1000) DEFAULT NULL);
COMMENT ON COLUMN sys_config.config_options IS '控件选项：select=值:显示名,number=最小值:最大值,switch=开:关';

-- 1) 登录验证码：布尔开关
UPDATE sys_config SET control_type = 'switch', config_options = 'true:false', remark = '开关参数：true 开启验证码，false 关闭验证码' WHERE config_key = 'sys.account.captchaEnabled';

-- 2) 日志保留天数：正整数，1~3650 天
UPDATE sys_config SET control_type = 'number', config_options = '1:3650', remark = '超过天数的操作日志 / 登录日志由定时任务清理（1~3650 天）' WHERE config_key = 'sys.log.keepDays';

-- 3) 单文件上传上限：正整数，受容器 multipart 上限约束
UPDATE sys_config SET control_type = 'number', config_options = '1:20', remark = '单位 MB；受容器 multipart 上限 20MB 约束，库里只能调小' WHERE config_key = 'sys.file.uploadMaxMb';

-- 4) 富文本编辑器：两选一下拉，显示名给运营看
UPDATE sys_config SET control_type = 'select', config_options = 'wangeditor-next:wangEditor Next,ueditor-plus:UEditor Plus', remark = '平台默认富文本编辑器；用户可在编辑器内临时切换' WHERE config_key = 'sys.editor.type';

-- ===== V10 system / V10__monitor_online_kickout.sql =====
-- =====================================================================
-- 凌霄 · 在线用户强退权限（v1.0 第十次迁移）
-- =====================================================================
-- 背景：
--   V2 已种入菜单 13（在线用户）及 list 权限码，但“强退”是危险操作：
--   被强退的人会立刻掉线，正在编辑的表单可能丢数据。它与“能看在线列表”
--   必须分开授权，避免只有查看权限的人顺手把别人踢下线。
--
-- 设计：
--   menu_type = 'F'，不进侧边栏，只提供 perms 码；
--   parent_id 指向菜单 13，角色授权树里挂在“在线用户”下方；
--   ID 沿用“菜单号 * 100 + 序号”规则：1301。
--
-- 注意：
--   本文件只新增数据，不修改 V2 / V8；Flyway 已执行过的版本不允许改内容。
--   授权用 NOT EXISTS 而不是 INSERT IGNORE，保持标准 SQL，
--   后续切 PostgreSQL / 达梦 / 金仓时不用改。
-- =====================================================================

-- 在线用户（菜单 13）
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1301, 'monitor:online:kickout', 13, '强制退出', 'F', NULL, NULL, 'platform:monitor:online:kickout', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 超级管理员补授新增按钮
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.perms = 'platform:monitor:online:kickout' AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V11 job / V11__job_schema.sql =====
-- =====================================================================
-- 凌霄 · 定时任务（v1.0 第十一次迁移）
-- =====================================================================
-- 背景：
--   V1 已建 sys_job / sys_job_log（RuoYi 风格字段），V2 种了一条演示任务。
--   本轮把“定时任务”从占位页做成真实能力，需要补三样东西：
--     1. 日志能按任务查：sys_job_log 增加 job_id、开始 / 结束 / 耗时、触发方式；
--     2. 集群不重复执行：新增 sys_job_lock，靠行级 UPDATE 抢锁；
--     3. 页面按钮权限：执行一次、改状态、看日志、清日志必须分开授权。
--
-- 设计说明：
--   - 调度实现是 Spring Task + 数据库锁，不建 QRTZ_* 表；
--   - sys_job_lock 一行对应一个任务，任务创建时写入，删除任务时清理；
--   - 锁按 lock_time + 超时时间失效，节点宕机后无需人工解锁；
--   - 按钮权限 ID 沿用“菜单号 * 100 + 序号”：2101~2107。
--
-- 注意：
--   本文件只新增 / 修正数据，不修改 V1 / V2；Flyway 已执行版本不允许改内容。
--   ALTER 拆成单列单句，MySQL / PostgreSQL / 达梦 / 金仓都按标准写法执行。
-- =====================================================================

-- 1) 任务日志补字段 -----------------------------------------------------
ALTER TABLE sys_job_log ADD (job_id bigint DEFAULT NULL);
COMMENT ON COLUMN sys_job_log.job_id IS '所属任务 ID';

ALTER TABLE sys_job_log ADD (trigger_type varchar(16) NOT NULL DEFAULT 'CRON');
COMMENT ON COLUMN sys_job_log.trigger_type IS '触发方式 CRON 调度 / MANUAL 手动';

ALTER TABLE sys_job_log ADD (start_time TIMESTAMP(3) DEFAULT NULL);
COMMENT ON COLUMN sys_job_log.start_time IS '开始时间';

ALTER TABLE sys_job_log ADD (end_time TIMESTAMP(3) DEFAULT NULL);
COMMENT ON COLUMN sys_job_log.end_time IS '结束时间';

ALTER TABLE sys_job_log ADD (duration_ms bigint DEFAULT NULL);
COMMENT ON COLUMN sys_job_log.duration_ms IS '耗时毫秒';

CREATE INDEX idx_job_log_job ON sys_job_log (job_id);

-- 2) 集群锁表 -----------------------------------------------------------
CREATE TABLE sys_job_lock (
  job_id bigint NOT NULL,
  lock_owner varchar(128) DEFAULT NULL,
  lock_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (job_id)
);
COMMENT ON TABLE sys_job_lock IS '定时任务集群锁';
COMMENT ON COLUMN sys_job_lock.lock_owner IS '持有者：hostname + UUID，便于排查';
COMMENT ON COLUMN sys_job_lock.lock_time IS '加锁时间；超过超时时间视为失效';

-- 3) 演示任务改用真实执行器 ---------------------------------------------
-- 原值 logCleanTask.clean 是“类.方法”风格，v1.0 的 JobHandler SPI 按名称查找，
-- 统一改成 systemLogClean（由 lx-module-system 提供实现）。
UPDATE sys_job SET invoke_target = 'systemLogClean', remark = '每天 02:00 清理超过 sys.log.keepDays 天的登录日志 / 操作日志；默认暂停' WHERE job_id = 1 AND invoke_target = 'logCleanTask.clean';

-- 4) 给已有任务补锁行 ---------------------------------------------------
-- 新任务由 Service 在创建时写入；这里只补 V2 种下的 job_id = 1。
INSERT INTO sys_job_lock (job_id, lock_owner, lock_time) SELECT j.job_id, NULL, NULL FROM sys_job j WHERE j.job_id = 1 AND NOT EXISTS (SELECT 1 FROM sys_job_lock l WHERE l.job_id = j.job_id);

-- 5) 任务日志保留天数参数 -----------------------------------------------
-- 每个内置参数都必须有人读：jobLogClean 执行器读取该键，避免任务日志无限增长。
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) VALUES (5, '任务日志保留天数', 'sys.job.logKeepDays', '30', 'Y', 'number', '1:3650', CURRENT_TIMESTAMP, '0', 0, '定时任务日志超过该天数由 jobLogClean 执行器清理（1~3650 天）');

-- 6) 定时任务按钮权限 ---------------------------------------------------
-- 菜单 21 已有 list 权限 platform:monitor:job:list，这里只补写操作按钮。
-- “执行一次”和“清空日志”都是危险动作，单独授权，避免只看列表的人误触。
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2101, 'monitor:job:add', 21, '新增任务', 'F', NULL, NULL, 'platform:monitor:job:add', NULL, 1, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2102, 'monitor:job:edit', 21, '编辑任务', 'F', NULL, NULL, 'platform:monitor:job:edit', NULL, 2, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2103, 'monitor:job:remove', 21, '删除任务', 'F', NULL, NULL, 'platform:monitor:job:remove', NULL, 3, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2104, 'monitor:job:changeStatus', 21, '启停任务', 'F', NULL, NULL, 'platform:monitor:job:changeStatus', NULL, 4, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2105, 'monitor:job:run', 21, '执行一次', 'F', NULL, NULL, 'platform:monitor:job:run', NULL, 5, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2106, 'monitor:job:log', 21, '执行日志', 'F', NULL, NULL, 'platform:monitor:job:log', NULL, 6, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (2107, 'monitor:job:log:clean', 21, '清空日志', 'F', NULL, NULL, 'platform:monitor:job:log:clean', NULL, 7, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

-- 超级管理员补授新增按钮
INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.perms IN ( 'platform:monitor:job:add', 'platform:monitor:job:edit', 'platform:monitor:job:remove', 'platform:monitor:job:changeStatus', 'platform:monitor:job:run', 'platform:monitor:job:log', 'platform:monitor:job:log:clean' ) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V12 generator / V12__generator_schema.sql =====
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

-- ===== V13 file / V13__file_image_variants.sql =====
-- =====================================================================
-- 凌霄 · 文件模块增量（V13）
-- =====================================================================
-- W3 门禁：图片上传后生成缩略图 / 中图。
-- 缩略图沿用 V3 的 thumb_path；本脚本补中图路径。
-- 两列都存相对存储路径（不含存储根目录），访问统一走
-- /api/file/{fileId}?size=thumb|medium，不直接暴露磁盘路径。
-- =====================================================================

ALTER TABLE sys_file ADD (medium_path varchar(500) DEFAULT NULL);
COMMENT ON COLUMN sys_file.medium_path IS '中图相对路径，最长边约 800px';

-- ===== V14 system / V14__login_security.sql =====
-- =====================================================================
-- 凌霄 · 登录安全（V14）
-- =====================================================================
-- 目标：
--   1) 连续登录失败达到阈值后锁定账号，到期自动解锁；
--   2) 密码复杂度策略参数化（off / basic / strong）；
--   3) 管理员可手动解锁，避免只能干等锁定时间。
--
-- 为什么把失败次数放数据库而不是缓存：
--   缓存（Caffeine）在重启后清零，攻击者重启窗口即可继续试错；
--   Redis 是可选依赖，单机不装时也要能工作。
--   放 sys_user 两列后，单实例、重启、后续多实例都读同一份状态。
--
-- 计数语义：
--   login_fail_count  连续失败次数，登录成功 / 解锁 / 重置密码时清零
--   lock_time         锁定截止时间，NULL 表示未锁定
--   锁定期间即使输入正确密码也不放行；到期后下一次尝试从 0 重新计数。
-- =====================================================================

ALTER TABLE sys_user ADD (login_fail_count int NOT NULL DEFAULT 0);
COMMENT ON COLUMN sys_user.login_fail_count IS '连续登录失败次数，成功登录 / 解锁后清零';
ALTER TABLE sys_user ADD (lock_time TIMESTAMP DEFAULT NULL);
COMMENT ON COLUMN sys_user.lock_time IS '锁定截止时间，NULL 表示未锁定';

-- ---------------------------------------------------------------------
-- 参数：三个 key 都有真实读取方
--   maxRetryCount / lockMinutes  → AuthService（登录失败处理）
--   passwordPolicy               → PasswordPolicy（新增用户 / 重置密码 / 自助改密）
-- config_type='Y' 表示内置参数：只允许改值，不允许改 key / 控件类型。
--
-- 主键说明：sys_config.config_id 不是自增列，由 MyBatis-Plus 雪花算法赋值，
-- 迁移里的种子数据必须写死。V2 占用 1~3，V5 占用 4，V11 占用 5，V12 占用 6，
-- 所以这里从 7 开始；运行期新建的参数是 19 位雪花 ID，不会撞号。
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) VALUES (7, '登录失败锁定阈值', 'sys.account.maxRetryCount', '5', 'Y', 'number', '3:10', CURRENT_TIMESTAMP, '0', 0, '连续登录失败达到该次数后锁定账号（3~10 次）');
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) VALUES (8, '账号锁定时长', 'sys.account.lockMinutes', '10', 'Y', 'number', '1:1440', CURRENT_TIMESTAMP, '0', 0, '账号锁定分钟数，到期自动解锁（1~1440 分钟）');
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) VALUES (9, '密码复杂度策略', 'sys.account.passwordPolicy', 'basic', 'Y', 'select', 'off:不校验,basic:至少 8 位且含字母和数字,strong:至少 10 位且含大写/小写/数字/符号', CURRENT_TIMESTAMP, '0', 0, '新增用户、管理员重置密码、个人中心改密时生效');

-- ---------------------------------------------------------------------
-- 按钮权限：解锁账号
-- menu_id=105 接在 V4 的用户按钮（101~104）之后，父菜单 5 = 用户管理。
-- ---------------------------------------------------------------------
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (105, 'system:user:unlock', 5, '解锁账号', 'F', NULL, NULL, 'platform:system:user:unlock', NULL, 5, '0', '0', 'system', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id = 105 AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V15 system / V15__system_role_dept.sql =====
-- =====================================================================
-- 凌霄 · 角色自定义数据范围（V15）
-- =====================================================================
-- 目的：
--   补齐 sys_role.data_scope = '2'（自定义部门）的落地表。
--   v1.0 早期没有这张表，保存 2 会被拒绝、历史数据降级为“仅本人”；
--   本次补齐后，2 与 1 / 3 / 4 / 5 走同一套 DataScopeService。
--
-- 语义：
--   - 一行表示“该角色的数据范围包含该部门”；
--   - 自定义范围是**精确集合**，不自动包含下级部门；
--     需要下级时请显式勾选，或改用 4 本部门及以下；
--   - 多角色时按并集取最大范围（见 DataScopeService）。
--
-- 约定：
--   - 不使用外键（与 V1 一致，跨表一致性由应用层保证）；
--   - (role_id, dept_id) 联合主键天然去重；
--   - dept_id 单列索引用于删除部门时清理关联。
-- =====================================================================

CREATE TABLE sys_role_dept (
  role_id bigint NOT NULL,
  dept_id bigint NOT NULL,
  PRIMARY KEY (role_id, dept_id)
);
COMMENT ON TABLE sys_role_dept IS '角色自定义数据范围：data_scope=2 时生效';
COMMENT ON COLUMN sys_role_dept.role_id IS '角色ID';
COMMENT ON COLUMN sys_role_dept.dept_id IS '部门ID';

CREATE INDEX idx_role_dept_dept ON sys_role_dept (dept_id);

-- ===== V16 system / V16__system_session_policy.sql =====
-- =====================================================================
-- 凌霄 · 会话策略（V16）
-- =====================================================================
-- 参数 sys.account.multiDeviceLogin：
--   false（默认）：单会话。新登录时注销该账号的全部旧 Token，
--                  在线用户列表每个账号最多 1 行；
--   true：允许多端同时在线，列表按 Token 一行展示，可单独强退。
--
-- 读取方只有 AuthService（通过 SessionPolicy），参数缺失 / 非法时按
-- 单会话处理：失败收紧，不会因为一个参数写错就悄悄放开多端。
--
-- 主键说明：sys_config.config_id 不是自增列，由 MyBatis-Plus 雪花算法赋值，
-- 迁移里的种子数据必须写死。V2 占用 1~3，V5 占用 4，V11 占用 5，V12 占用 6，
-- V14 占用 7~9，所以这里用 10；运行期新建的参数是 19 位雪花 ID，不会撞号。
-- =====================================================================

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) VALUES (10, '允许多端登录', 'sys.account.multiDeviceLogin', 'false', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭时新登录会踢掉该账号的旧会话（默认关闭）');

-- ===== V17 system / V17__fix_config_encoding.sql =====
-- =====================================================================
-- 凌霄 · 修复参数名乱码（V17）
-- =====================================================================
-- 现象：参数设置页 sys.account.maxRetryCount 的中文名显示成 ????????。
--
-- 根因：V14 的种子数据本身是 UTF-8 中文，但迁移应用后不久，一个验证脚本
-- 通过 PUT /api/admin/system/config/{id} 改值，请求体不是 UTF-8，
-- 把 config_name / remark 覆盖成了问号（行内 update_time 与 V14 应用时间只差 28 秒）。
-- 同一个 INSERT 里的另外两行正常，所以不是迁移文件编码问题。
--
-- 这次修复做两件事：
--   1) 把内置参数名 / 说明恢复成中文；
--   2) 前端参数名改为走 i18n（config.sys.account.maxRetryCount），
--      以后即使库里再被写脏，页面也不会显示乱码。
--
-- 只按 config_key 更新，可重复执行；新装环境 V14 已是正确中文，等价于空操作。
-- =====================================================================

UPDATE sys_config SET config_name = '登录失败锁定阈值', remark = '连续登录失败达到该次数后锁定账号（3~10 次）', update_time = CURRENT_TIMESTAMP WHERE config_key = 'sys.account.maxRetryCount';

-- ===== V18 system / V18__menu_module_code.sql =====
-- =====================================================================
-- 凌霄 · 菜单模块归属修正（V18）
-- =====================================================================
-- 背景：
--   sys_menu 从 V1 起就有 module_code，但定时任务 / 代码生成器一直挂在
--   system 下。结果是关闭 job / generator 后接口 404、菜单仍然下发，
--   点进去只能看到占位页。
--
-- 本轮把菜单归属改到真实模块：
--   job        → tool:job、monitor:job:*（任务 CRUD / 执行日志）
--   generator  → tool:gen、tool:gen:*（导入 / 配置 / 预览 / 下载）
--
-- 基座目录「系统工具」保持 system；模块关闭后，它的子节点会被过滤，
-- 目录本身由 AuthService 的 pruneEmptyDirectories 一并隐藏。
--
-- 说明：Flyway 版本号全局递增，模块目录按开关裁剪；关闭模块时已执行的
-- 迁移记录保留在 flyway_schema_history，重新开启不会重复执行。
-- =====================================================================

UPDATE sys_menu SET module_code = 'job' WHERE module_code = 'system' AND (menu_key = 'tool:job' OR menu_key LIKE 'monitor:job:%');

UPDATE sys_menu SET module_code = 'generator' WHERE module_code = 'system' AND menu_key LIKE 'tool:gen%';

-- ===== V19 system / V19__system_user_social.sql =====
-- =====================================================================
-- 迁移 — 平台用户第三方账号绑定（V19）
-- =====================================================================
-- 用途
--   为后台用户接入第三方登录（微信 / QQ / GitHub / 企业微信等）预留绑定表。
--   本轮只建表，不写 Provider 实现；接入时只需新增 provider 适配器，
--   不再改表结构。
--
-- 设计取舍
--   1. 与 sys_user 一对多：一个后台账号可绑定多个第三方；
--      同一个 (provider, open_id) 只能绑定一个后台账号。
--   2. 不把 open_id / union_id 塞进 sys_user：
--      第三方字段随 Provider 增加而增加，塞主表会让用户表变成协议字段仓库。
--   3. 不建外键：与项目其它表一致，删除用户时由应用层清理绑定。
--   4. raw_data 保留平台返回的原始 JSON，便于排查与后续补字段；
--      其中可能含敏感信息，接口不得原样下发。
--   5. nickname / avatar 是“第三方当时返回的快照”，用于首次建号；
--      用户之后在个人中心改过的资料以 sys_user 为准，不回写覆盖。
--
-- 说明：该表当前没有代码读写，属于第三方登录的 schema 预留；
--       没有配置 Provider 时不会产生任何副作用。
-- =====================================================================

CREATE TABLE sys_user_social (
  social_id bigint NOT NULL,
  user_id bigint NOT NULL,
  provider varchar(32) NOT NULL,
  open_id varchar(128) NOT NULL,
  union_id varchar(128) DEFAULT NULL,
  nickname varchar(64) DEFAULT NULL,
  avatar varchar(255) DEFAULT NULL,
  raw_data CLOB,
  last_login_time TIMESTAMP(3) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (social_id),
  CONSTRAINT uk_social_provider_open UNIQUE (provider, open_id)
);
COMMENT ON TABLE sys_user_social IS '平台用户-第三方账号绑定';
COMMENT ON COLUMN sys_user_social.provider IS 'wechat_mp / wechat_open / qq / github / gitee / dingtalk';
COMMENT ON COLUMN sys_user_social.open_id IS '第三方用户唯一标识';
COMMENT ON COLUMN sys_user_social.union_id IS '跨应用统一标识（微信等平台提供）';
COMMENT ON COLUMN sys_user_social.nickname IS '首次授权时的第三方昵称快照';
COMMENT ON COLUMN sys_user_social.avatar IS '首次授权时的第三方头像快照（URL 或 fileId）';
COMMENT ON COLUMN sys_user_social.raw_data IS '平台返回的原始 JSON，仅排障用，不对外下发';

CREATE INDEX idx_social_user ON sys_user_social (user_id);
CREATE INDEX idx_social_union ON sys_user_social (union_id);

-- ===== V20 cms / V20__cms_schema.sql =====
-- =====================================================================
-- 迁移 — CMS 基础结构（V20）
-- =====================================================================
-- 范围（v1.1 第一刀）
--   cms_site            站点：多站点 / 域名 / SEO 默认值
--   cms_category        栏目：parent_id 树 + 闭包表，便于取子树
--   cms_category_closure 栏目闭包：ancestor_id / category_id / depth
--   cms_article         文章：草稿 / 发布 / 下线 + 正文 HTML
--   cms_tag             标签
--   cms_article_tag     文章-标签关联
--
-- 约束
--   1. 只建 cms_*，不碰 sys_* 业务表；菜单在 V21 单独幂等导入。
--   2. 文件只存 fileId / URL（cover），不建 cms_file。
--   3. 作者只存 author_id（sys_user.user_id）+ author_name 快照，
--      不建跨模块外键；用户删除后文章仍可显示历史署名。
--   4. 不用数据库外键：与项目其它模块一致，删除走应用层校验。
--   5. 富文本正文由服务端 HtmlSanitizer 清洗后入库，DB 不承担 XSS 防线。
--
-- 版本号：Flyway 版本全局递增，模块目录按开关裁剪；
--         关闭 CMS 时本迁移不执行，重新开启后补跑。
-- =====================================================================

CREATE TABLE cms_site (
  site_id bigint NOT NULL,
  site_key varchar(64) NOT NULL,
  site_name varchar(100) NOT NULL,
  domain varchar(255) DEFAULT NULL,
  logo varchar(255) DEFAULT NULL,
  seo_title varchar(200) DEFAULT NULL,
  seo_keywords varchar(255) DEFAULT NULL,
  seo_description varchar(500) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (site_id),
  CONSTRAINT uk_cms_site_key UNIQUE (site_key)
);
COMMENT ON TABLE cms_site IS 'CMS 站点';
COMMENT ON COLUMN cms_site.site_key IS '稳定键，菜单/门户/脚本引用用';
COMMENT ON COLUMN cms_site.domain IS '绑定域名，可空；多站点时用于门户识别';
COMMENT ON COLUMN cms_site.logo IS 'fileId 或 http(s) URL';
COMMENT ON COLUMN cms_site.status IS '0启用 1停用';

CREATE TABLE cms_category (
  category_id bigint NOT NULL,
  site_id bigint NOT NULL,
  parent_id bigint NOT NULL DEFAULT 0,
  category_key varchar(64) NOT NULL,
  category_name varchar(100) NOT NULL,
  slug varchar(100) DEFAULT NULL,
  path varchar(255) DEFAULT NULL,
  template varchar(100) DEFAULT NULL,
  icon varchar(64) DEFAULT NULL,
  cover varchar(255) DEFAULT NULL,
  seo_title varchar(200) DEFAULT NULL,
  seo_keywords varchar(255) DEFAULT NULL,
  seo_description varchar(500) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  visible char(1) NOT NULL DEFAULT '0',
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (category_id),
  CONSTRAINT uk_cms_category_key UNIQUE (site_id, category_key)
);
COMMENT ON TABLE cms_category IS 'CMS 栏目';
COMMENT ON COLUMN cms_category.category_key IS '站点内稳定键，栏目迁移/门户路径用';
COMMENT ON COLUMN cms_category.slug IS '门户 URL 片段';
COMMENT ON COLUMN cms_category.path IS '门户完整路径，可空；由应用层拼';
COMMENT ON COLUMN cms_category.template IS '列表模板标识，v1.3 门户使用';
COMMENT ON COLUMN cms_category.cover IS 'fileId 或 URL';
COMMENT ON COLUMN cms_category.visible IS '0显示 1隐藏';
COMMENT ON COLUMN cms_category.status IS '0启用 1停用';

CREATE TABLE cms_category_closure (
  category_id bigint NOT NULL,
  ancestor_id bigint NOT NULL,
  depth int NOT NULL,
  PRIMARY KEY (category_id, ancestor_id)
);
COMMENT ON TABLE cms_category_closure IS 'CMS 栏目闭包';
COMMENT ON COLUMN cms_category_closure.depth IS '0=自身，1=父级，依此类推';

CREATE TABLE cms_article (
  article_id bigint NOT NULL,
  site_id bigint NOT NULL,
  category_id bigint NOT NULL,
  title varchar(200) NOT NULL,
  slug varchar(200) DEFAULT NULL,
  summary varchar(500) DEFAULT NULL,
  cover varchar(255) DEFAULT NULL,
  content CLOB,
  author_id bigint DEFAULT NULL,
  author_name varchar(64) DEFAULT NULL,
  source varchar(100) DEFAULT NULL,
  source_url varchar(255) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  publish_time TIMESTAMP(3) DEFAULT NULL,
  view_count bigint NOT NULL DEFAULT 0,
  sort int NOT NULL DEFAULT 0,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (article_id)
);
COMMENT ON TABLE cms_article IS 'CMS 文章';
COMMENT ON COLUMN cms_article.slug IS '门户 URL 片段，站点内建议唯一';
COMMENT ON COLUMN cms_article.cover IS 'fileId 或 URL';
COMMENT ON COLUMN cms_article.content IS '已清洗的 HTML';
COMMENT ON COLUMN cms_article.author_id IS 'sys_user.user_id；第三方作者可空';
COMMENT ON COLUMN cms_article.author_name IS '署名快照，用户改名不回溯历史文章';
COMMENT ON COLUMN cms_article.status IS '0草稿 1已发布 2已下线';

CREATE TABLE cms_tag (
  tag_id bigint NOT NULL,
  site_id bigint NOT NULL,
  tag_name varchar(64) NOT NULL,
  tag_key varchar(64) NOT NULL,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (tag_id),
  CONSTRAINT uk_cms_tag_key UNIQUE (site_id, tag_key)
);
COMMENT ON TABLE cms_tag IS 'CMS 标签';
COMMENT ON COLUMN cms_tag.tag_key IS '站点内稳定键 / 门户 URL 片段';
COMMENT ON COLUMN cms_tag.status IS '0启用 1停用';

CREATE TABLE cms_article_tag (
  article_id bigint NOT NULL,
  tag_id bigint NOT NULL,
  PRIMARY KEY (article_id, tag_id)
);
COMMENT ON TABLE cms_article_tag IS 'CMS 文章-标签';

CREATE INDEX idx_cms_site_domain ON cms_site (domain);
CREATE INDEX idx_cms_category_parent ON cms_category (site_id, parent_id);
CREATE INDEX idx_cms_category_status ON cms_category (site_id, status);
CREATE INDEX idx_cms_closure_ancestor ON cms_category_closure (ancestor_id, depth);
CREATE INDEX idx_cms_article_list ON cms_article (site_id, status, publish_time);
CREATE INDEX idx_cms_article_category ON cms_article (category_id, status);
CREATE INDEX idx_cms_article_slug ON cms_article (site_id, slug);
CREATE INDEX idx_cms_article_author ON cms_article (author_id);
CREATE INDEX idx_cms_tag_name ON cms_tag (site_id, tag_name);
CREATE INDEX idx_cms_article_tag_tag ON cms_article_tag (tag_id);

-- ===== V21 cms / V21__cms_menu.sql =====
-- =====================================================================
-- 迁移 — CMS 菜单与权限（V21）
-- =====================================================================
-- 约定
--   - menu_id 从 3000 起，避开 system / file / job / generator 已用区间。
--   - module_code = 'cms'，CMS 关闭时 AuthService 按模块过滤，菜单不下发。
--   - 用 INSERT IGNORE：本脚本由 Flyway 只执行一次；手工重复导入也不会
--     产生重复菜单或重复授权（menu_key / 主键都会挡住）。
--   - 只给超级管理员（role_id=1）授权；普通角色由管理员在角色页勾选。
--
-- 权限码
--   platform:cms:site:list|add|edit|remove
--   platform:cms:category:list|add|edit|remove
--   platform:cms:article:list|add|edit|remove|publish|offline
--   platform:cms:tag:list|add|edit|remove
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3000, 'cms', 0, '内容管理', 'M', '/cms', NULL, NULL, 'documentation', 0, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3010, 'cms:site', 3000, '站点管理', 'C', '/cms/site', 'cms/site/index', 'platform:cms:site:list', 'monitor', 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3020, 'cms:category', 3000, '栏目管理', 'C', '/cms/category', 'cms/category/index', 'platform:cms:category:list', 'tree-table', 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3030, 'cms:article', 3000, '文章管理', 'C', '/cms/article', 'cms/article/index', 'platform:cms:article:list', 'form', 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3040, 'cms:tag', 3000, '标签管理', 'C', '/cms/tag', 'cms/tag/index', 'platform:cms:tag:list', 'dict', 4, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3011, 'cms:site:add', 3010, '新增站点', 'F', NULL, NULL, 'platform:cms:site:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3012, 'cms:site:edit', 3010, '编辑站点', 'F', NULL, NULL, 'platform:cms:site:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3013, 'cms:site:remove', 3010, '删除站点', 'F', NULL, NULL, 'platform:cms:site:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3021, 'cms:category:add', 3020, '新增栏目', 'F', NULL, NULL, 'platform:cms:category:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3022, 'cms:category:edit', 3020, '编辑栏目', 'F', NULL, NULL, 'platform:cms:category:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3023, 'cms:category:remove',3020, '删除栏目', 'F', NULL, NULL, 'platform:cms:category:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3031, 'cms:article:add', 3030, '新增文章', 'F', NULL, NULL, 'platform:cms:article:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3032, 'cms:article:edit', 3030, '编辑文章', 'F', NULL, NULL, 'platform:cms:article:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3033, 'cms:article:remove', 3030, '删除文章', 'F', NULL, NULL, 'platform:cms:article:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3034, 'cms:article:publish',3030, '发布文章', 'F', NULL, NULL, 'platform:cms:article:publish', NULL, 4, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3035, 'cms:article:offline',3030, '下线文章', 'F', NULL, NULL, 'platform:cms:article:offline', NULL, 5, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3041, 'cms:tag:add', 3040, '新增标签', 'F', NULL, NULL, 'platform:cms:tag:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3042, 'cms:tag:edit', 3040, '编辑标签', 'F', NULL, NULL, 'platform:cms:tag:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3043, 'cms:tag:remove', 3040, '删除标签', 'F', NULL, NULL, 'platform:cms:tag:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, menu_id FROM sys_menu WHERE module_code = 'cms';

-- ===== V22 cms / V22__cms_article_recycle.sql =====
-- =====================================================================
-- 迁移 — CMS 文章回收站（V22）
-- =====================================================================
-- 范围
--   1. cms_article 增加软删除审计列：delete_by / delete_by_name / delete_time
--   2. 回收站列表索引 (del_flag, delete_time)
--   3. 新增“回收站”菜单与恢复 / 彻底删除按钮权限
--
-- 约定
--   - 删除仍是逻辑删除（del_flag='1'），标签关联保留，恢复后标签不丢；
--     彻底删除时才清理 cms_article_tag。
--   - 操作人存 ID + 昵称快照，不跨模块 JOIN sys_user，符合 CMS 模块边界。
--   - 新 SQL 不用 INSERT IGNORE / ON DUPLICATE KEY 等 MySQL 方言；
--     menu_id 已存在时跳过，保证手工重复执行也安全。
-- =====================================================================

ALTER TABLE cms_article ADD (delete_by bigint DEFAULT NULL);

ALTER TABLE cms_article ADD (delete_by_name varchar(64) DEFAULT NULL);

ALTER TABLE cms_article ADD (delete_time TIMESTAMP(3) DEFAULT NULL);

CREATE INDEX idx_cms_article_del ON cms_article (del_flag, delete_time);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3050, 'cms:recycle', 3000, '回收站', 'C', '/cms/recycle', 'cms/recycle/index', 'platform:cms:article:recycle', 'delete', 5, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3050);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3051, 'cms:article:restore', 3050, '恢复文章', 'F', NULL, NULL, 'platform:cms:article:restore', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3051);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3052, 'cms:article:purge', 3050, '彻底删除', 'F', NULL, NULL, 'platform:cms:article:purge', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3052);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'cms' AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V23 cms / V23__cms_article_schedule.sql =====
-- =====================================================================
-- 迁移 — CMS 文章定时发布（V23）
-- =====================================================================
-- 范围
--   1. cms_article 增加 schedule_time：计划发布时间
--   2. 调度扫描索引 (status, schedule_time)
--   3. 新增“定时发布”按钮权限（设置与取消共用）
--
-- 约定
--   - 新增状态 '3'（定时待发布）：文章仍不可见，到点由后台调度改为 '1'（已发布）。
--   - publish_time 仍是“首次发布时间”，到点发布时为空才写入计划时间；
--     schedule_time 到点后清空，不参与历史展示。
--   - 调度用「条件 UPDATE 抢占」而不是全局锁：多实例同时扫描时，
--     只有第一个把 status 从 '3' 改成 '1' 的实例算成功，天然幂等。
--   - 索引与菜单插入保持可移植：不用 INSERT IGNORE / ON DUPLICATE KEY。
-- =====================================================================

ALTER TABLE cms_article ADD (schedule_time TIMESTAMP(3) DEFAULT NULL);

CREATE INDEX idx_cms_article_schedule ON cms_article (status, schedule_time);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3053, 'cms:article:schedule', 3030, '定时发布', 'F', NULL, NULL, 'platform:cms:article:schedule', NULL, 6, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3053);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id = 3053 AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = 3053);

-- ===== V24 cms / V24__cms_article_version.sql =====
-- =====================================================================
-- 迁移 — CMS 文章内容版本（V24）
-- =====================================================================
-- 范围
--   1. cms_article_version：文章内容快照（标题 / 正文 / 栏目 / 标签等）
--   2. 每篇文章版本号自增，唯一约束 (article_id, version_no)
--   3. 新增“历史版本 / 回滚”按钮权限
--
-- 约定
--   - 版本只覆盖内容字段：标题、slug、摘要、封面、正文、来源、栏目、标签、状态；
--     排序 / 备注 / 作者等元数据不进入快照。
--   - content_hash 用于相邻快照去重，避免“保存了但内容没变”也产生版本。
--   - 版本保留数量由应用层配置 lx.cms.version-keep 控制，超出后删最旧的。
--   - 快照是审计数据，不做逻辑删除；文章彻底删除时一起清理。
--   - 菜单插入继续用 INSERT ... SELECT ... WHERE NOT EXISTS，不用 MySQL 方言。
-- =====================================================================

CREATE TABLE cms_article_version (
  version_id bigint NOT NULL,
  article_id bigint NOT NULL,
  site_id bigint NOT NULL,
  version_no int NOT NULL,
  change_type varchar(20) NOT NULL,
  category_id bigint DEFAULT NULL,
  title varchar(200) NOT NULL,
  slug varchar(200) DEFAULT NULL,
  summary varchar(500) DEFAULT NULL,
  cover varchar(255) DEFAULT NULL,
  content CLOB,
  source varchar(100) DEFAULT NULL,
  source_url varchar(255) DEFAULT NULL,
  tag_ids varchar(1000) DEFAULT NULL,
  status char(1) DEFAULT NULL,
  content_hash varchar(64) NOT NULL,
  operator_id bigint DEFAULT NULL,
  operator_name varchar(64) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (version_id),
  CONSTRAINT uk_cms_article_version_no UNIQUE (article_id, version_no)
);
COMMENT ON TABLE cms_article_version IS 'CMS 文章内容版本';
COMMENT ON COLUMN cms_article_version.change_type IS 'create / edit / publish / rollback / restore';
COMMENT ON COLUMN cms_article_version.tag_ids IS '逗号分隔的标签 ID 快照';
COMMENT ON COLUMN cms_article_version.status IS '快照时的文章状态';
COMMENT ON COLUMN cms_article_version.content_hash IS 'SHA-256，用于相邻版本去重';

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3054, 'cms:article:version', 3030, '历史版本', 'F', NULL, NULL, 'platform:cms:article:version', NULL, 7, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3054);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3055, 'cms:article:rollback', 3030, '回滚版本', 'F', NULL, NULL, 'platform:cms:article:rollback', NULL, 8, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3055);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (3054, 3055) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

CREATE INDEX idx_cms_article_version_article ON cms_article_version (article_id, version_no);

-- ===== V25 member / V25__member_schema.sql =====
-- =====================================================================
-- 迁移 — 会员模块（V25）
-- =====================================================================
-- 范围
--   1. mem_level          会员等级（含 3 条种子：注册 / 活跃 / VIP）
--   2. mem_user           会员账号（与 sys_user 物理隔离）
--   3. mem_password_reset 找回密码验证码（只存 BCrypt 哈希）
--   4. mem.* 参数种子     验证码 / 密码策略 / 锁定 / 多端登录 / 注册必填
--   5. 会员管理菜单与按钮权限（menu_id 4000 段，module_code = 'member'）
--
-- 约定
--   - 表名统一 mem_ 前缀；只操作 mem_*，不碰 sys_user / sys_role 的业务数据。
--   - 会员与平台后台不共 Token、不共权限缓存；member_id / user_id 互不引用。
--   - tenant_id 单租户部署固定 0，唯一性都带 tenant_id，给后续 SaaS 化留位。
--   - 用户名 / 手机号 / 邮箱不建唯一键：逻辑删除后要允许同名重新注册，
--     带 del_flag 的唯一键会在“两条已删除记录”上互相冲突，唯一性由应用层保证。
--   - 菜单与参数都写 NOT EXISTS，重复导入不产生重复行，不使用 INSERT IGNORE。
--   - sys_config.config_id 非自增，必须写死：V2 占 1~3、V5 占 4、V11/V12 占 5~6、
--     V14 占 7~9、V16 占 10；本脚本从 11 起占用 11~18。
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. 会员等级
-- ---------------------------------------------------------------------
CREATE TABLE mem_level (
  level_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  level_code varchar(32) NOT NULL,
  level_name varchar(64) NOT NULL,
  min_growth int NOT NULL DEFAULT 0,
  max_growth int DEFAULT NULL,
  benefits_json varchar(2000) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (level_id),
  CONSTRAINT uk_mem_level_code UNIQUE (tenant_id, level_code)
);
COMMENT ON TABLE mem_level IS '会员等级';
COMMENT ON COLUMN mem_level.level_code IS '租户内稳定键，例如 registered / active / vip';
COMMENT ON COLUMN mem_level.min_growth IS '区间下界，含';
COMMENT ON COLUMN mem_level.max_growth IS '区间上界，含；NULL 表示不封顶';
COMMENT ON COLUMN mem_level.benefits_json IS '权益 JSON，v1.2 预留';
COMMENT ON COLUMN mem_level.sort IS '升序，越小等级越低';
COMMENT ON COLUMN mem_level.status IS '0 启用 / 1 停用';

INSERT INTO mem_level (level_id, tenant_id, level_code, level_name, min_growth, max_growth, sort, status, create_time, del_flag, version, remark) SELECT 1, 0, 'registered', '注册会员', 0, 999, 1, '0', CURRENT_TIMESTAMP, '0', 0, '注册即获得，默认等级' WHERE NOT EXISTS (SELECT 1 FROM mem_level WHERE level_id = 1);

INSERT INTO mem_level (level_id, tenant_id, level_code, level_name, min_growth, max_growth, sort, status, create_time, del_flag, version, remark) SELECT 2, 0, 'active', '活跃会员', 1000, 4999, 2, '0', CURRENT_TIMESTAMP, '0', 0, '成长值达到 1000 后升级' WHERE NOT EXISTS (SELECT 1 FROM mem_level WHERE level_id = 2);

INSERT INTO mem_level (level_id, tenant_id, level_code, level_name, min_growth, max_growth, sort, status, create_time, del_flag, version, remark) SELECT 3, 0, 'vip', 'VIP 会员', 5000, NULL, 3, '0', CURRENT_TIMESTAMP, '0', 0, '成长值达到 5000 后升级，不封顶' WHERE NOT EXISTS (SELECT 1 FROM mem_level WHERE level_id = 3);

-- ---------------------------------------------------------------------
-- 2. 会员账号
-- ---------------------------------------------------------------------
CREATE TABLE mem_user (
  member_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  username varchar(64) NOT NULL,
  nickname varchar(64) NOT NULL,
  password varchar(100) NOT NULL,
  mobile varchar(32) DEFAULT NULL,
  email varchar(128) DEFAULT NULL,
  avatar varchar(255) DEFAULT NULL,
  sex char(1) NOT NULL DEFAULT '2',
  level_id bigint DEFAULT NULL,
  points int NOT NULL DEFAULT 0,
  growth int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  register_channel varchar(20) NOT NULL DEFAULT 'web',
  register_ip varchar(64) DEFAULT NULL,
  login_ip varchar(64) DEFAULT NULL,
  login_time TIMESTAMP(3) DEFAULT NULL,
  login_fail_count int NOT NULL DEFAULT 0,
  lock_time TIMESTAMP(3) DEFAULT NULL,
  last_active_time TIMESTAMP(3) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (member_id)
);
COMMENT ON TABLE mem_user IS '前台会员账号';
COMMENT ON COLUMN mem_user.username IS '登录账号，租户内应用层唯一';
COMMENT ON COLUMN mem_user.password IS 'BCrypt 哈希，接口只写不读';
COMMENT ON COLUMN mem_user.avatar IS 'fileId 或 http(s) 外链，不建 mem_file';
COMMENT ON COLUMN mem_user.sex IS '0 男 / 1 女 / 2 未知';
COMMENT ON COLUMN mem_user.points IS '可消耗积分';
COMMENT ON COLUMN mem_user.growth IS '成长值，只增不减';
COMMENT ON COLUMN mem_user.status IS '0 正常 / 1 停用';
COMMENT ON COLUMN mem_user.register_channel IS 'web / h5 / app / admin';
COMMENT ON COLUMN mem_user.lock_time IS '锁定截止时间，NULL 表示未锁定';

-- ---------------------------------------------------------------------
-- 3. 找回密码验证码（一次性，审计数据不做逻辑删除）
-- ---------------------------------------------------------------------
CREATE TABLE mem_password_reset (
  reset_id bigint NOT NULL,
  member_id bigint NOT NULL,
  account varchar(128) DEFAULT NULL,
  code_hash varchar(100) NOT NULL,
  expire_time TIMESTAMP(3) NOT NULL,
  used char(1) NOT NULL DEFAULT '0',
  create_time TIMESTAMP(3) NOT NULL,
  use_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (reset_id)
);
COMMENT ON TABLE mem_password_reset IS '会员找回密码验证码';
COMMENT ON COLUMN mem_password_reset.account IS '申请时使用的账号，仅用于排查';
COMMENT ON COLUMN mem_password_reset.code_hash IS '验证码 BCrypt 哈希';
COMMENT ON COLUMN mem_password_reset.used IS '0 未使用 / 1 已使用';

-- ---------------------------------------------------------------------
-- 4. 会员参数种子
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 11, '会员验证码开关', 'mem.security.captchaEnabled', 'true', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '会员注册 / 登录 / 找回密码是否要求图形验证码；同时受 lx.captcha.enabled 总闸控制' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 11);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 12, '会员密码策略', 'mem.security.passwordPolicy', 'basic', 'Y', 'select', 'off:不校验,basic:至少8位且含字母和数字,strong:至少10位且含大小写数字和符号', CURRENT_TIMESTAMP, '0', 0, '只在注册 / 找回 / 改密 / 后台重置时校验；登录不校验，避免策略调整挡住老用户' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 12);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 13, '会员登录失败阈值', 'mem.account.maxRetryCount', '5', 'Y', 'number', '3:10', CURRENT_TIMESTAMP, '0', 0, '连续失败达到该次数锁定会员账号（3~10 次）' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 13);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 14, '会员账号锁定时长', 'mem.account.lockMinutes', '10', 'Y', 'number', '1:1440', CURRENT_TIMESTAMP, '0', 0, '锁定后多少分钟自动解锁（1~1440 分钟）' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 14);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 15, '会员允许多端登录', 'mem.account.multiDeviceLogin', 'false', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭时新登录踢掉该会员的全部旧会话；开启后允许多端并存' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 15);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 16, '会员注册手机号必填', 'mem.register.mobileRequired', 'false', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '开启后注册必须填写手机号；关闭时可只填用户名和密码' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 16);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 17, '会员注册邮箱必填', 'mem.register.emailRequired', 'false', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '开启后注册必须填写邮箱；关闭时邮箱选填' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 17);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 18, '找回密码验证码有效期', 'mem.register.resetCodeExpireMinutes', '10', 'Y', 'number', '5:60', CURRENT_TIMESTAMP, '0', 0, '会员找回密码验证码有效分钟数（5~60 分钟）' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 18);

-- ---------------------------------------------------------------------
-- 5. 会员管理菜单与权限
-- ---------------------------------------------------------------------
-- 权限码
--   platform:member:user:list|query|add|edit|remove|resetPwd|status
-- 会员端不读取任何 platform:* 权限码，这里只控制后台页面与按钮。

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4000, 'member', 0, '会员管理', 'M', '/member', NULL, NULL, 'peoples', 5, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4000);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4010, 'member:user', 4000, '会员列表', 'C', '/member/user', 'member/user/index', 'platform:member:user:list', 'user', 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4010);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4011, 'member:user:query', 4010, '会员详情', 'F', NULL, NULL, 'platform:member:user:query', NULL, 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4011);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4012, 'member:user:add', 4010, '新增会员', 'F', NULL, NULL, 'platform:member:user:add', NULL, 2, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4012);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4013, 'member:user:edit', 4010, '编辑会员', 'F', NULL, NULL, 'platform:member:user:edit', NULL, 3, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4013);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4014, 'member:user:status', 4010, '启停会员', 'F', NULL, NULL, 'platform:member:user:status', NULL, 4, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4014);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4015, 'member:user:resetPwd', 4010, '重置密码', 'F', NULL, NULL, 'platform:member:user:resetPwd', NULL, 5, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4015);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4016, 'member:user:remove', 4010, '删除会员', 'F', NULL, NULL, 'platform:member:user:remove', NULL, 6, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4016);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'member' AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

CREATE INDEX idx_mem_level_sort ON mem_level (tenant_id, sort);
CREATE INDEX idx_mem_user_username ON mem_user (tenant_id, username);
CREATE INDEX idx_mem_user_mobile ON mem_user (tenant_id, mobile);
CREATE INDEX idx_mem_user_email ON mem_user (tenant_id, email);
CREATE INDEX idx_mem_user_level ON mem_user (tenant_id, level_id);
CREATE INDEX idx_mem_user_create_time ON mem_user (create_time);
CREATE INDEX idx_mem_password_reset_member ON mem_password_reset (member_id, used, create_time);
CREATE INDEX idx_mem_password_reset_expire ON mem_password_reset (expire_time);

-- ===== V26 member / V26__member_security_hardening.sql =====
-- =====================================================================
-- 迁移 — 会员安全补口（V26）
-- =====================================================================
-- 范围
--   1. 注册 / 登录 / 找回密码 / 重置密码限流参数
--   2. 图形验证码错误次数上限
--   3. 真实短信 / 邮件通道的开发开关说明
--
-- 约定
--   - 只新增 sys_config，不改 V25 已落库的表结构。
--   - config_id 非自增：V25 占用 11~18，本脚本从 19 起占 19~25。
--   - 参数删除后模块回退代码默认值，不影响登录 / 注册流程。
--   - 限流只挡短时间脚本重放；登录失败锁定仍以 mem_user 落库字段为准。
-- =====================================================================

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 19, '会员验证码错误次数上限', 'mem.security.captchaMaxAttempts', '3', 'Y', 'number', '1:10', CURRENT_TIMESTAMP, '0', 0, '同一图形验证码允许输错的次数，达到上限后验证码立即作废' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 19);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 20, '会员注册限流次数', 'mem.register.rateLimitCount', '5', 'Y', 'number', '1:100', CURRENT_TIMESTAMP, '0', 0, '同一用户名 / IP 在窗口内允许的注册请求数；IP 阈值自动放宽为账号阈值的 10 倍' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 20);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 21, '会员注册限流窗口', 'mem.register.rateLimitMinutes', '10', 'Y', 'number', '1:1440', CURRENT_TIMESTAMP, '0', 0, '会员注册限流窗口分钟数' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 21);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 22, '会员登录限流次数', 'mem.account.loginRateLimitCount', '30', 'Y', 'number', '1:1000', CURRENT_TIMESTAMP, '0', 0, '同一账号 / IP 在窗口内允许的登录请求数；与登录失败锁定相互独立' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 22);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 23, '会员登录限流窗口', 'mem.account.loginRateLimitMinutes', '10', 'Y', 'number', '1:1440', CURRENT_TIMESTAMP, '0', 0, '会员登录限流窗口分钟数' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 23);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 24, '会员找回密码限流次数', 'mem.register.resetRateLimitCount', '5', 'Y', 'number', '1:100', CURRENT_TIMESTAMP, '0', 0, '同一账号 / IP 在窗口内允许的找回密码与重置密码请求数，IP 阈值自动放宽为账号阈值的 10 倍' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 24);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 25, '会员找回密码限流窗口', 'mem.register.resetRateLimitMinutes', '10', 'Y', 'number', '1:1440', CURRENT_TIMESTAMP, '0', 0, '会员找回密码与重置密码限流窗口分钟数' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 25);

-- ===== V27 member / V27__member_channel_config.sql =====
-- =====================================================================
-- 迁移 — 会员消息通道配置（V27）
-- =====================================================================
-- 范围
--   1. mem_channel_config        短信 / 邮件通道配置（dev / prod、服务商、密钥）
--   2. 会员管理 → 渠道配置菜单与按钮权限（menu_id 4020 段）
--
-- 约定
--   - 每个通道一行，channel_type 唯一：sms / email。
--   - 默认 mode=dev，使用写日志的开发实现，开箱可用。
--   - 密钥落库但接口只写不读；生产上线前由运营在后台填写并切到 prod。
--   - 切 prod 前必须由部署方提供 MemberSmsSender / MemberEmailSender 实现，
--     否则后台保存会被拒绝，避免找回密码静默失效。
--   - 菜单与角色授权写 NOT EXISTS，重复导入不产生重复行。
-- =====================================================================

CREATE TABLE mem_channel_config (
  config_id bigint NOT NULL,
  channel_type varchar(16) NOT NULL,
  mode varchar(16) NOT NULL DEFAULT 'dev',
  provider varchar(32) DEFAULT NULL,
  endpoint varchar(255) DEFAULT NULL,
  access_key varchar(128) DEFAULT NULL,
  access_secret varchar(255) DEFAULT NULL,
  sign_name varchar(64) DEFAULT NULL,
  template_code varchar(64) DEFAULT NULL,
  sender varchar(128) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (config_id),
  CONSTRAINT uk_mem_channel_type UNIQUE (channel_type)
);
COMMENT ON TABLE mem_channel_config IS '会员消息通道配置';
COMMENT ON COLUMN mem_channel_config.channel_type IS 'sms / email';
COMMENT ON COLUMN mem_channel_config.mode IS 'dev 开发日志 / prod 生产通道';
COMMENT ON COLUMN mem_channel_config.provider IS 'dev / aliyun / tencent / smtp / custom';
COMMENT ON COLUMN mem_channel_config.endpoint IS '服务商接口地址；SMTP 可填主机与端口';
COMMENT ON COLUMN mem_channel_config.access_secret IS '只写不读，接口不回显';
COMMENT ON COLUMN mem_channel_config.sign_name IS '短信签名';
COMMENT ON COLUMN mem_channel_config.template_code IS '短信模板编码';
COMMENT ON COLUMN mem_channel_config.sender IS '邮件发件人 / 短信发送方标识';
COMMENT ON COLUMN mem_channel_config.status IS '0 启用 / 1 停用';

INSERT INTO mem_channel_config (config_id, channel_type, mode, provider, status, create_time, del_flag, version, remark) SELECT 1, 'sms', 'dev', 'dev', '0', CURRENT_TIMESTAMP, '0', 0, '短信通道：默认开发实现只写日志；生产需实现 MemberSmsSender 后切到 prod' WHERE NOT EXISTS (SELECT 1 FROM mem_channel_config WHERE config_id = 1);

INSERT INTO mem_channel_config (config_id, channel_type, mode, provider, status, create_time, del_flag, version, remark) SELECT 2, 'email', 'dev', 'dev', '0', CURRENT_TIMESTAMP, '0', 0, '邮件通道：默认开发实现只写日志；生产需实现 MemberEmailSender 后切到 prod' WHERE NOT EXISTS (SELECT 1 FROM mem_channel_config WHERE config_id = 2);

-- ---------------------------------------------------------------------
-- 会员管理 → 渠道配置
-- ---------------------------------------------------------------------
-- 权限码
--   platform:member:channel:query|edit|test

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4020, 'member:channel', 4000, '渠道配置', 'C', '/member/channel', 'member/channel/index', 'platform:member:channel:query', 'message', 2, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4020);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4021, 'member:channel:edit', 4020, '编辑渠道', 'F', NULL, NULL, 'platform:member:channel:edit', NULL, 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4021);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4022, 'member:channel:test', 4020, '测试发送', 'F', NULL, NULL, 'platform:member:channel:test', NULL, 2, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4022);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (4020, 4021, 4022) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V28 member / V28__member_settings.sql =====
-- =====================================================================
-- 迁移 — 会员设置页与运行期总开关（V28）
-- =====================================================================
-- 范围
--   1. 新增运行期开关 mem.enabled，放在「系统管理 → 参数设置」；
--   2. 新增「会员管理 → 会员设置」页面，集中管理其余 mem.* 参数；
--   3. 菜单与按钮权限（menu_id 4030 段，module_code = 'member'）。
--
-- 约定
--   - 总开关仍是 sys_config 参数，不是 Spring 模块开关：
--     lx.module.modules.member.enabled 决定是否装配会员 Bean（启动期、需重启）；
--     mem.enabled 决定运行期是否对用户开放（改完立即生效、不需要重启）。
--   - 其余会员参数从通用参数页移出，按 mem. 前缀在会员设置页展示，
--     通用参数页用 excludeConfigKeyPrefix=mem. 排除。
--   - sys_config.config_id 非自增，必须写死：V25 占 11~18、V26 占 19~25，
--     本脚本占用 26。
--   - 菜单与角色授权都写 NOT EXISTS，重复导入不产生重复行。
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. 会员功能总开关（系统管理 → 参数设置）
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 26, '会员功能开关', 'mem.enabled', 'true', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭后门户会员注册 / 登录 / 个人中心不可用，会员管理菜单与后台会员接口同时关闭；改完立即生效，不需要重启' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 26);

-- ---------------------------------------------------------------------
-- 2. 会员管理 → 会员设置
-- ---------------------------------------------------------------------
-- 权限码
--   platform:system:config:list|edit
--   会员设置页编辑的是 sys_config，因此沿用参数管理权限；
--   菜单归属 member 模块，会员总开关关闭时随模块菜单一起隐藏。

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4030, 'member:setting', 4000, '会员设置', 'C', '/member/setting', 'member/setting/index', 'platform:system:config:list', 'setting', 3, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4030);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4031, 'member:setting:edit', 4030, '保存会员设置', 'F', NULL, NULL, 'platform:system:config:edit', NULL, 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4031);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (4030, 4031) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

-- ===== V29 member / V29__member_interaction.sql =====
-- =====================================================================
-- 迁移 — 会员互动：收藏与点赞（V29）
-- =====================================================================
-- 范围
--   1. mem_favorite  会员收藏文章
--   2. mem_like      会员点赞文章
--
-- 约定
--   - 只存 member_id + article_id，不建跨模块外键，不复制标题 / 封面；
--     文章是否可见由 CMS 门户接口负责，会员模块不依赖 CMS 类。
--   - 收藏 / 点赞是“取消即删”的轻量关系，不做逻辑删除，避免同一会员
--     再次收藏时撞上 del_flag 唯一键；重复收藏由唯一键兜底。
--   - tenant_id 单租户部署固定 0，唯一键带 tenant_id，给后续 SaaS 化留位。
-- =====================================================================

CREATE TABLE mem_favorite (
  favorite_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  member_id bigint NOT NULL,
  article_id bigint NOT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (favorite_id),
  CONSTRAINT uk_mem_favorite_member_article UNIQUE (tenant_id, member_id, article_id)
);
COMMENT ON TABLE mem_favorite IS '会员收藏文章';

CREATE TABLE mem_like (
  like_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  member_id bigint NOT NULL,
  article_id bigint NOT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (like_id),
  CONSTRAINT uk_mem_like_member_article UNIQUE (tenant_id, member_id, article_id)
);
COMMENT ON TABLE mem_like IS '会员点赞文章';

CREATE INDEX idx_mem_favorite_member_time ON mem_favorite (tenant_id, member_id, create_time);
CREATE INDEX idx_mem_favorite_article ON mem_favorite (tenant_id, article_id);
CREATE INDEX idx_mem_like_member_time ON mem_like (tenant_id, member_id, create_time);
CREATE INDEX idx_mem_like_article ON mem_like (tenant_id, article_id);

-- ===== V30 member / V30__member_comment.sql =====
-- =====================================================================
-- 迁移 — 会员评论与后台审核（V30）
-- =====================================================================
-- 范围
--   1. mem_comment           会员对文章的评论，先审核后展示
--   2. mem.comment.enabled   评论运行期开关（会员管理 → 会员设置）
--   3. 评论管理菜单与按钮权限（menu_id 4040 段，module_code = 'member'）
--
-- 约定
--   - 只存 member_id + article_id，不建跨模块外键，不复制文章标题；
--     文章是否可见仍由 CMS 门户接口负责。
--   - 新评论默认待审核（status='0'），后台通过（'1'）后门户才展示；
--     拒绝（'2'）保留记录与审核备注，便于追溯。
--   - 后台删除是逻辑删除（del_flag=1），不物理删除审核记录。
--   - sys_config.config_id 非自增，必须写死：V25 占 11~18、V26 占 19~25、
--     V28 占 26，本脚本占用 27。
--   - 菜单与角色授权都写 NOT EXISTS，重复导入不产生重复行。
-- =====================================================================

CREATE TABLE mem_comment (
  comment_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  article_id bigint NOT NULL,
  member_id bigint NOT NULL,
  content varchar(1000) NOT NULL,
  status char(1) NOT NULL DEFAULT '0',
  audit_by bigint DEFAULT NULL,
  audit_time TIMESTAMP(3) DEFAULT NULL,
  audit_remark varchar(255) DEFAULT NULL,
  create_ip varchar(64) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (comment_id)
);
COMMENT ON TABLE mem_comment IS '会员文章评论';
COMMENT ON COLUMN mem_comment.status IS '0 待审核 / 1 已通过 / 2 已拒绝';

-- ---------------------------------------------------------------------
-- 1. 评论运行期开关（会员管理 → 会员设置）
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 27, '评论功能开关', 'mem.comment.enabled', 'true', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭后门户评论读取与提交接口返回“评论功能已关闭”；后台评论审核仍可查看与清理历史评论' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 27);

-- ---------------------------------------------------------------------
-- 2. 会员管理 → 评论管理
-- ---------------------------------------------------------------------
-- 权限码
--   platform:member:comment:list|audit|remove
-- 评论开关只影响 /api/app/** 与 /api/app/public/**；后台审核不受影响。

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4040, 'member:comment', 4000, '评论管理', 'C', '/member/comment', 'member/comment/index', 'platform:member:comment:list', 'comment', 2, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4040);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4041, 'member:comment:audit', 4040, '审核评论', 'F', NULL, NULL, 'platform:member:comment:audit', NULL, 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4041);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4042, 'member:comment:remove', 4040, '删除评论', 'F', NULL, NULL, 'platform:member:comment:remove', NULL, 2, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4042);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (4040, 4041, 4042) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

CREATE INDEX idx_mem_comment_article ON mem_comment (tenant_id, article_id, status, create_time);
CREATE INDEX idx_mem_comment_member ON mem_comment (tenant_id, member_id, create_time);
CREATE INDEX idx_mem_comment_status ON mem_comment (tenant_id, status, create_time);

-- ===== V31 member / V31__member_oauth.sql =====
-- =====================================================================
-- 迁移 — 会员第三方登录（V31）
-- =====================================================================
-- 范围
--   1. mem_oauth_provider  第三方登录服务商配置（启停、ClientId / Secret、回调、端点覆写）
--   2. mem_user_social     会员与第三方账号的绑定关系
--   3. mem.oauth.*         第三方登录总开关 / 自动建号 / 门户地址
--   4. 第三方登录菜单与按钮权限（menu_id 4050 段，module_code = 'member'）
--
-- 约定
--   - 只存 member_id，不建跨模块外键；与平台后台 sys_user_social 完全分开。
--   - 服务商端点只作为“内置默认值”，后台可覆写；密钥只写不读，接口返回是否已配置。
--   - 登录流程走一次性 state，回调后再用一次性 ticket 把会话交给门户，Token 不出现在 URL。
--   - sys_config.config_id 非自增，必须写死：V25 占 11~18、V26 占 19~25、
--     V28 占 26、V30 占 27，本脚本占用 28~30。
--   - 菜单与角色授权都写 NOT EXISTS，重复导入不产生重复行。
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. 服务商配置
-- ---------------------------------------------------------------------
CREATE TABLE mem_oauth_provider (
  tenant_id bigint NOT NULL DEFAULT 0,
  provider varchar(32) NOT NULL,
  display_name varchar(64) NOT NULL,
  status char(1) NOT NULL DEFAULT '1',
  client_id varchar(255) DEFAULT NULL,
  client_secret CLOB,
  redirect_uri varchar(500) DEFAULT NULL,
  scope varchar(500) DEFAULT NULL,
  authorize_url varchar(500) DEFAULT NULL,
  token_url varchar(500) DEFAULT NULL,
  user_info_url varchar(500) DEFAULT NULL,
  extra_json varchar(2000) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (tenant_id, provider)
);
COMMENT ON TABLE mem_oauth_provider IS '会员第三方登录服务商配置';
COMMENT ON COLUMN mem_oauth_provider.provider IS '稳定编码，例如 wechat_open / github';
COMMENT ON COLUMN mem_oauth_provider.status IS '0 启用 / 1 停用';
COMMENT ON COLUMN mem_oauth_provider.client_secret IS 'ClientSecret / AppSecret / 私钥；接口只写不读';
COMMENT ON COLUMN mem_oauth_provider.redirect_uri IS '留空时按门户地址自动生成回调';
COMMENT ON COLUMN mem_oauth_provider.scope IS '留空使用内置默认 scope';
COMMENT ON COLUMN mem_oauth_provider.authorize_url IS '留空使用内置授权端点';
COMMENT ON COLUMN mem_oauth_provider.token_url IS '留空使用内置换 Token 端点';
COMMENT ON COLUMN mem_oauth_provider.user_info_url IS '留空使用内置用户信息端点';
COMMENT ON COLUMN mem_oauth_provider.extra_json IS '预留：PKCE / 团队 ID / 密钥 ID 等服务商差异参数';

-- 内置服务商：默认全部停用，填写 ClientId / Secret 后再打开开关。
INSERT INTO mem_oauth_provider (tenant_id, provider, display_name, status, sort, create_time) SELECT 0, t.provider, t.display_name, '1', t.sort, CURRENT_TIMESTAMP FROM ( SELECT 'wechat_open' AS provider, '微信开放平台' AS display_name, 10 AS sort UNION ALL SELECT 'wechat_mp', '微信公众号', 20 UNION ALL SELECT 'qq', 'QQ', 30 UNION ALL SELECT 'weibo', '新浪微博', 40 UNION ALL SELECT 'alipay', '支付宝', 50 UNION ALL SELECT 'douyin', '抖音', 60 UNION ALL SELECT 'dingtalk', '钉钉', 70 UNION ALL SELECT 'gitee', 'Gitee', 80 UNION ALL SELECT 'github', 'GitHub', 110 UNION ALL SELECT 'gitlab', 'GitLab', 120 UNION ALL SELECT 'google', 'Google', 130 UNION ALL SELECT 'microsoft', 'Microsoft', 140 UNION ALL SELECT 'apple', 'Apple', 150 UNION ALL SELECT 'facebook', 'Facebook', 160 UNION ALL SELECT 'x', 'X (Twitter)', 170 UNION ALL SELECT 'linkedin', 'LinkedIn', 180 UNION ALL SELECT 'discord', 'Discord', 190 UNION ALL SELECT 'line', 'LINE', 200 UNION ALL SELECT 'kakao', 'Kakao', 210 UNION ALL SELECT 'naver', 'Naver', 220 UNION ALL SELECT 'amazon', 'Amazon', 230 UNION ALL SELECT 'yahoo', 'Yahoo', 240 UNION ALL SELECT 'reddit', 'Reddit', 250 UNION ALL SELECT 'slack', 'Slack', 260 UNION ALL SELECT 'twitch', 'Twitch', 270 UNION ALL SELECT 'spotify', 'Spotify', 280 ) t WHERE NOT EXISTS ( SELECT 1 FROM mem_oauth_provider p WHERE p.tenant_id = 0 AND p.provider = t.provider );

-- ---------------------------------------------------------------------
-- 2. 会员第三方账号绑定
-- ---------------------------------------------------------------------
CREATE TABLE mem_user_social (
  social_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  member_id bigint NOT NULL,
  provider varchar(32) NOT NULL,
  open_id varchar(128) NOT NULL,
  union_id varchar(128) DEFAULT NULL,
  nickname varchar(64) DEFAULT NULL,
  avatar varchar(255) DEFAULT NULL,
  raw_data varchar(4000) DEFAULT NULL,
  last_login_time TIMESTAMP(3) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (social_id),
  CONSTRAINT uk_mem_user_social_open UNIQUE (tenant_id, provider, open_id)
);
COMMENT ON TABLE mem_user_social IS '会员第三方账号绑定';
COMMENT ON COLUMN mem_user_social.nickname IS '首次授权时的昵称快照';
COMMENT ON COLUMN mem_user_social.avatar IS '首次授权时的头像快照';
COMMENT ON COLUMN mem_user_social.raw_data IS '最近一次用户信息 JSON，仅排障用，接口不下发';

-- ---------------------------------------------------------------------
-- 3. 第三方登录参数（会员管理 → 会员设置）
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 28, '第三方登录总开关', 'mem.oauth.enabled', 'false', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭后门户登录 / 注册页不展示第三方登录入口，授权与回调接口返回“第三方登录已关闭”；已绑定关系保留' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 28);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 29, '第三方登录自动建号', 'mem.oauth.autoRegister', 'true', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '开启后首次第三方授权可直接创建会员账号；关闭时必须先登录再绑定，未绑定的授权返回 not_bound' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 29);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 30, '门户对外地址', 'mem.oauth.portalBaseUrl', 'http://127.0.0.1:3000', 'Y', 'input', NULL, CURRENT_TIMESTAMP, '0', 0, '第三方登录回调后跳回门户的根地址，例如 https://www.example.com；生产环境必须改成真实域名' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 30);

-- ---------------------------------------------------------------------
-- 4. 会员管理 → 第三方登录
-- ---------------------------------------------------------------------
-- 权限码
--   platform:member:oauth:list|edit
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4050, 'member:oauth', 4000, '第三方登录', 'C', '/member/oauth', 'member/oauth/index', 'platform:member:oauth:list', 'link', 4, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4050);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4051, 'member:oauth:edit', 4050, '编辑第三方登录', 'F', NULL, NULL, 'platform:member:oauth:edit', NULL, 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4051);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (4050, 4051) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

CREATE INDEX idx_mem_user_social_member ON mem_user_social (tenant_id, member_id);
CREATE INDEX idx_mem_user_social_union ON mem_user_social (tenant_id, provider, union_id);

-- ===== V32 member / V32__member_oauth_wechat_mini.sql =====
-- =====================================================================
-- 迁移 — 会员第三方登录补充微信小程序（V32）
-- =====================================================================
-- 背景
--   V31 已覆盖微信开放平台 / 公众号，但小程序没有网页授权入口：
--   客户端先 wx.login()，再把 code 交给 POST /api/app/auth/oauth/mini-login。
--   本脚本只补一条服务商种子，默认停用；门户不会展示按钮。
-- =====================================================================

INSERT INTO mem_oauth_provider (tenant_id, provider, display_name, status, sort, create_time) SELECT 0, 'wechat_mini', '微信小程序', '1', 25, CURRENT_TIMESTAMP WHERE NOT EXISTS ( SELECT 1 FROM mem_oauth_provider p WHERE p.tenant_id = 0 AND p.provider = 'wechat_mini' );

-- ===== V33 member / V33__member_account_uniqueness.sql =====
-- =====================================================================
-- 迁移 — 会员账号唯一性、密码标记与第三方绑定约束（V33）
-- =====================================================================
-- 范围
--   1. mem_user：password_set 标记、用户名 / 手机号 / 邮箱唯一键
--   2. mem_user_social：已验证联系方式快照、会员 + 平台唯一键
--   3. mem_merge_log：后台账号合并审计
--   4. 会员账号合并按钮权限（menu_id 4017）
--
-- 约定
--   - 唯一键用生成列排除逻辑删除行：del_flag='0' 才生成值，删除后为 NULL；
--     MySQL 唯一索引允许多个 NULL，因此同一个用户名可以重新注册。
--   - 唯一键带 tenant_id，单租户部署固定 0，给后续 SaaS 化留位。
--   - password_set：0 未设置（第三方自动建号）/ 1 已设置；老数据按注册渠道回填。
--   - mem_user_social 唯一键 (tenant_id, member_id, provider)：同一会员同一平台
--     只保留一条绑定；open_id 维度的唯一键 V31 已存在。
--   - 执行前可先跑本文件末尾的“重复数据预检”查询；本库检查结果为空。
--   - 菜单与角色授权都写 NOT EXISTS，重复导入不产生重复行。
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. 会员密码标记
-- ---------------------------------------------------------------------
ALTER TABLE mem_user ADD (password_set char(1) NOT NULL DEFAULT '0');
COMMENT ON COLUMN mem_user.password_set IS '0 未设置（第三方自动建号）/ 1 已设置';

-- 老会员全部有真实密码；第三方渠道创建的老账号保留未设置状态，
-- 后续首次设置密码时再改为 1。
UPDATE mem_user SET password_set = CASE WHEN register_channel = 'oauth' THEN '0' ELSE '1' END;

-- ---------------------------------------------------------------------
-- 2. 登录标识唯一键（生成列 + 唯一索引）
-- ---------------------------------------------------------------------
ALTER TABLE mem_user ADD (username_key varchar(64) GENERATED ALWAYS AS (CASE WHEN del_flag = '0' THEN username ELSE NULL END) STORED);
COMMENT ON COLUMN mem_user.username_key IS '未删除行的用户名，用于唯一约束';
ALTER TABLE mem_user ADD (mobile_key varchar(32) GENERATED ALWAYS AS (CASE WHEN del_flag = '0' AND mobile IS NOT NULL AND mobile <> '' THEN mobile ELSE NULL END) STORED);
COMMENT ON COLUMN mem_user.mobile_key IS '未删除行且非空的手机号，用于唯一约束';
ALTER TABLE mem_user ADD (email_key varchar(128) GENERATED ALWAYS AS (CASE WHEN del_flag = '0' AND email IS NOT NULL AND email <> '' THEN email ELSE NULL END) STORED);
COMMENT ON COLUMN mem_user.email_key IS '未删除行且非空的邮箱，用于唯一约束';

DROP INDEX idx_mem_user_username;
DROP INDEX idx_mem_user_mobile;
DROP INDEX idx_mem_user_email;

ALTER TABLE mem_user ADD CONSTRAINT uk_mem_user_username UNIQUE (tenant_id, username_key);
ALTER TABLE mem_user ADD CONSTRAINT uk_mem_user_mobile UNIQUE (tenant_id, mobile_key);
ALTER TABLE mem_user ADD CONSTRAINT uk_mem_user_email UNIQUE (tenant_id, email_key);

-- ---------------------------------------------------------------------
-- 3. 第三方绑定：已验证联系方式与“会员 + 平台”唯一键
-- ---------------------------------------------------------------------
ALTER TABLE mem_user_social ADD (email varchar(128) DEFAULT NULL);
COMMENT ON COLUMN mem_user_social.email IS '平台返回并确认已验证的邮箱';
ALTER TABLE mem_user_social ADD (mobile varchar(32) DEFAULT NULL);
COMMENT ON COLUMN mem_user_social.mobile IS '平台返回并确认已验证的手机号';
ALTER TABLE mem_user_social ADD (email_verified char(1) NOT NULL DEFAULT '0');
COMMENT ON COLUMN mem_user_social.email_verified IS '0 未验证 / 1 已验证';
ALTER TABLE mem_user_social ADD (mobile_verified char(1) NOT NULL DEFAULT '0');
COMMENT ON COLUMN mem_user_social.mobile_verified IS '0 未验证 / 1 已验证';

-- 历史数据理论上不会有同一会员同一平台多条；若存在，保留最早的一条，
-- 避免加唯一键时失败。真正需要合并的账号由后台合并工具处理。
DELETE FROM mem_user_social WHERE ROWID IN (SELECT dup.ROWID FROM mem_user_social dup JOIN mem_user_social keep ON keep.tenant_id = dup.tenant_id AND keep.member_id = dup.member_id AND keep.provider = dup.provider AND keep.social_id < dup.social_id);

ALTER TABLE mem_user_social ADD CONSTRAINT uk_mem_user_social_member UNIQUE (tenant_id, member_id, provider);

-- ---------------------------------------------------------------------
-- 4. 账号合并审计
-- ---------------------------------------------------------------------
CREATE TABLE mem_merge_log (
  merge_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  source_member_id bigint NOT NULL,
  target_member_id bigint NOT NULL,
  source_username varchar(64) DEFAULT NULL,
  target_username varchar(64) DEFAULT NULL,
  favorite_moved int NOT NULL DEFAULT 0,
  favorite_skipped int NOT NULL DEFAULT 0,
  like_moved int NOT NULL DEFAULT 0,
  like_skipped int NOT NULL DEFAULT 0,
  comment_moved int NOT NULL DEFAULT 0,
  social_moved int NOT NULL DEFAULT 0,
  social_skipped int NOT NULL DEFAULT 0,
  operator_id bigint DEFAULT NULL,
  remark varchar(500) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (merge_id)
);
COMMENT ON TABLE mem_merge_log IS '会员账号合并审计';

-- ---------------------------------------------------------------------
-- 5. 会员列表 → 合并账号
-- ---------------------------------------------------------------------
-- 权限码：platform:member:user:merge
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4017, 'member:user:merge', 4010, '合并账号', 'F', NULL, NULL, 'platform:member:user:merge', NULL, 7, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4017);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, 4017 WHERE NOT EXISTS ( SELECT 1 FROM sys_role_menu WHERE role_id = 1 AND menu_id = 4017 );

-- ---------------------------------------------------------------------
-- 6. 重复数据预检（只读，便于运维在升级前排查）
-- ---------------------------------------------------------------------
-- 升级前执行以下查询；返回任何一行都说明需要先人工处理重复账号，
-- 否则唯一索引会因 Duplicate entry 失败：
--
--   SELECT 'username' AS field_name, username AS field_value,
--          COUNT(*) AS duplicate_count, GROUP_CONCAT(member_id) AS member_ids
--     FROM mem_user WHERE del_flag = '0'
--    GROUP BY username HAVING COUNT(*) > 1
--   UNION ALL
--   SELECT 'mobile', mobile, COUNT(*), GROUP_CONCAT(member_id)
--     FROM mem_user WHERE del_flag = '0' AND mobile IS NOT NULL AND mobile <> ''
--    GROUP BY mobile HAVING COUNT(*) > 1
--   UNION ALL
--   SELECT 'email', email, COUNT(*), GROUP_CONCAT(member_id)
--     FROM mem_user WHERE del_flag = '0' AND email IS NOT NULL AND email <> ''
--    GROUP BY email HAVING COUNT(*) > 1;

CREATE INDEX idx_mem_merge_target ON mem_merge_log (tenant_id, target_member_id, create_time);

-- ===== V34 member / V34__member_contact_change.sql =====
-- =====================================================================
-- 迁移 — 会员手机号 / 邮箱换绑与密码重置补强（V34）
-- =====================================================================
-- 范围
--   1. mem_contact_change    手机号 / 邮箱换绑验证码（只存 BCrypt 哈希）
--   2. mem.account.contact*  换绑验证码有效期与限流参数
--
-- 约定
--   - 换绑只接受已登录会员，验证码发送到“新联系方式”，验证的是新值归属；
--     已设置密码的账号发码前还要校验当前密码，避免会话被盗后直接改绑。
--   - 验证码一次性使用；申请新码时同会员同类型的旧码立即作废。
--   - 不物理删除联系方式，只改 mem_user.mobile / email；
--     唯一键由 V33 的生成列兜底，换绑前应用层仍会做友好校验。
--   - sys_config.config_id 非自增，必须写死：V25 占 11~18、V26 占 19~25、
--     V28 占 26、V30 占 27、V31 占 28~30；本脚本占 31~33。
-- =====================================================================

CREATE TABLE mem_contact_change (
  change_id bigint NOT NULL,
  member_id bigint NOT NULL,
  contact_type varchar(16) NOT NULL,
  old_value varchar(128) DEFAULT NULL,
  new_value varchar(128) NOT NULL,
  code_hash varchar(100) NOT NULL,
  expire_time TIMESTAMP(3) NOT NULL,
  used char(1) NOT NULL DEFAULT '0',
  request_ip varchar(64) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  use_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (change_id)
);
COMMENT ON TABLE mem_contact_change IS '会员手机号 / 邮箱换绑验证码';
COMMENT ON COLUMN mem_contact_change.contact_type IS 'mobile / email';
COMMENT ON COLUMN mem_contact_change.old_value IS '申请时的旧联系方式，仅审计';
COMMENT ON COLUMN mem_contact_change.new_value IS '待绑定的新手机号 / 邮箱';
COMMENT ON COLUMN mem_contact_change.code_hash IS '验证码 BCrypt 哈希';
COMMENT ON COLUMN mem_contact_change.used IS '0 未使用 / 1 已使用';

-- ---------------------------------------------------------------------
-- 换绑参数
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 31, '换绑验证码有效期', 'mem.account.contactCodeExpireMinutes', '10', 'Y', 'number', '5:60', CURRENT_TIMESTAMP, '0', 0, '更换手机号 / 邮箱的验证码有效分钟数（5~60 分钟）' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 31);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 32, '换绑验证码限流次数', 'mem.account.contactRateLimitCount', '5', 'Y', 'number', '1:100', CURRENT_TIMESTAMP, '0', 0, '同一会员 / IP 在窗口内允许的换绑发码与确认次数；IP 阈值自动放宽为会员阈值的 10 倍' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 32);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 33, '换绑验证码限流窗口', 'mem.account.contactRateLimitMinutes', '10', 'Y', 'number', '1:1440', CURRENT_TIMESTAMP, '0', 0, '会员换绑手机号 / 邮箱的限流窗口分钟数' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 33);

CREATE INDEX idx_mem_contact_change_member ON mem_contact_change (member_id, contact_type, used, create_time);
CREATE INDEX idx_mem_contact_change_expire ON mem_contact_change (expire_time);

-- ===== V35 cms / V35__cms_model_page_nav.sql =====
-- =====================================================================
-- 迁移 — CMS 第三刀：内容模型、单页、导航、区块 / 轮播与草稿预览（V35）
-- =====================================================================
-- 范围（v1.3）
--   cms_model             站点级内容模型（内置 article / gallery / page）
--   cms_model_field       模型字段定义（文本 / 富文本 / 图片 / 文件 / 单选 / 多选 / 日期 / 数字）
--   cms_content_ext       扩展字段 JSON（owner_type = article / page）
--   cms_page              单页（关于我们 / 联系方式）
--   cms_nav / cms_nav_item 顶部 / 页脚 / 移动端导航与树形导航项
--   cms_block             可复用内容块 / 首页推荐位
--   cms_banner            轮播图（起止时间 + 排序）
--   cms_preview_ticket    一次性草稿预览票据
--   cms_category.model_id 栏目绑定内容模型；空值兼容旧数据，服务层回退文章模型
--
-- 约束
--   1. 只建 cms_*，不碰 sys_* 业务表；菜单在 V36 单独幂等导入。
--   2. 文件只存 fileId / URL，不建 cms_file。
--   3. 不建跨模块外键；导航目标、模型引用都由服务层校验。
--   4. 正文 HTML 由服务端 HtmlSanitizer 清洗后入库，DB 不承担 XSS 防线。
--   5. 版本号全局递增；关闭 CMS 时本迁移不执行，重新开启后补跑。
-- =====================================================================

ALTER TABLE cms_category ADD (model_id bigint DEFAULT NULL);
COMMENT ON COLUMN cms_category.model_id IS '内容模型；空=内置文章模型';

CREATE INDEX idx_cms_category_model ON cms_category (site_id, model_id);

CREATE TABLE cms_model (
  model_id bigint NOT NULL,
  site_id bigint NOT NULL,
  model_key varchar(64) NOT NULL,
  model_name varchar(100) NOT NULL,
  model_type varchar(16) NOT NULL DEFAULT 'article',
  built_in char(1) NOT NULL DEFAULT '0',
  status char(1) NOT NULL DEFAULT '0',
  sort int NOT NULL DEFAULT 0,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (model_id),
  CONSTRAINT uk_cms_model_key UNIQUE (site_id, model_key)
);
COMMENT ON TABLE cms_model IS 'CMS 内容模型';
COMMENT ON COLUMN cms_model.model_type IS 'article / gallery / page';
COMMENT ON COLUMN cms_model.built_in IS '1=内置模型，不可删除 / 改 key';
COMMENT ON COLUMN cms_model.status IS '0启用 1停用';

CREATE TABLE cms_model_field (
  field_id bigint NOT NULL,
  model_id bigint NOT NULL,
  site_id bigint NOT NULL,
  field_key varchar(64) NOT NULL,
  field_name varchar(100) NOT NULL,
  field_type varchar(32) NOT NULL,
  is_required char(1) NOT NULL DEFAULT '0',
  default_value varchar(500) DEFAULT NULL,
  options_json CLOB,
  validation_json varchar(1000) DEFAULT NULL,
  is_list char(1) NOT NULL DEFAULT '0',
  is_search char(1) NOT NULL DEFAULT '0',
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (field_id),
  CONSTRAINT uk_cms_model_field_key UNIQUE (model_id, field_key)
);
COMMENT ON TABLE cms_model_field IS 'CMS 模型字段';
COMMENT ON COLUMN cms_model_field.field_type IS 'text/textarea/richtext/number/date/select/checkbox/image/images/file';
COMMENT ON COLUMN cms_model_field.is_required IS '1=必填';
COMMENT ON COLUMN cms_model_field.options_json IS '选项：[{"label":"A","value":"a"}]';
COMMENT ON COLUMN cms_model_field.validation_json IS '长度 / 正则 / 范围等附加校验';

CREATE TABLE cms_content_ext (
  ext_id bigint NOT NULL,
  site_id bigint NOT NULL,
  owner_type varchar(16) NOT NULL,
  owner_id bigint NOT NULL,
  model_id bigint DEFAULT NULL,
  ext_json CLOB,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (ext_id),
  CONSTRAINT uk_cms_content_ext_owner UNIQUE (owner_type, owner_id)
);
COMMENT ON TABLE cms_content_ext IS 'CMS 内容扩展字段';
COMMENT ON COLUMN cms_content_ext.owner_type IS 'article / page';
COMMENT ON COLUMN cms_content_ext.ext_json IS '扩展字段 JSON';

CREATE TABLE cms_page (
  page_id bigint NOT NULL,
  site_id bigint NOT NULL,
  model_id bigint DEFAULT NULL,
  page_key varchar(100) NOT NULL,
  page_name varchar(100) NOT NULL,
  title varchar(200) DEFAULT NULL,
  summary varchar(500) DEFAULT NULL,
  cover varchar(255) DEFAULT NULL,
  content CLOB,
  template varchar(100) DEFAULT NULL,
  seo_title varchar(200) DEFAULT NULL,
  seo_keywords varchar(255) DEFAULT NULL,
  seo_description varchar(500) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  publish_time TIMESTAMP(3) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (page_id),
  CONSTRAINT uk_cms_page_key UNIQUE (site_id, page_key)
);
COMMENT ON TABLE cms_page IS 'CMS 单页';
COMMENT ON COLUMN cms_page.page_key IS '站点内稳定键 / 门户 URL';
COMMENT ON COLUMN cms_page.cover IS 'fileId 或 URL';
COMMENT ON COLUMN cms_page.content IS '已清洗的 HTML';
COMMENT ON COLUMN cms_page.status IS '0草稿 1已发布 2已下线';

CREATE TABLE cms_nav (
  nav_id bigint NOT NULL,
  site_id bigint NOT NULL,
  nav_key varchar(64) NOT NULL,
  nav_name varchar(100) NOT NULL,
  position varchar(16) NOT NULL DEFAULT 'top',
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (nav_id),
  CONSTRAINT uk_cms_nav_key UNIQUE (site_id, nav_key)
);
COMMENT ON TABLE cms_nav IS 'CMS 导航';
COMMENT ON COLUMN cms_nav.position IS 'top / footer / mobile';
COMMENT ON COLUMN cms_nav.status IS '0启用 1停用';

CREATE TABLE cms_nav_item (
  item_id bigint NOT NULL,
  nav_id bigint NOT NULL,
  site_id bigint NOT NULL,
  parent_id bigint NOT NULL DEFAULT 0,
  item_name varchar(100) NOT NULL,
  target_type varchar(16) NOT NULL DEFAULT 'link',
  target_id bigint DEFAULT NULL,
  url varchar(500) DEFAULT NULL,
  icon varchar(64) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  visible char(1) NOT NULL DEFAULT '0',
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (item_id)
);
COMMENT ON TABLE cms_nav_item IS 'CMS 导航项';
COMMENT ON COLUMN cms_nav_item.target_type IS 'category / page / link';
COMMENT ON COLUMN cms_nav_item.visible IS '0显示 1隐藏';
COMMENT ON COLUMN cms_nav_item.status IS '0启用 1停用';

CREATE TABLE cms_block (
  block_id bigint NOT NULL,
  site_id bigint NOT NULL,
  block_key varchar(64) NOT NULL,
  block_name varchar(100) NOT NULL,
  block_type varchar(16) NOT NULL DEFAULT 'html',
  content CLOB,
  cover varchar(255) DEFAULT NULL,
  link_url varchar(500) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (block_id),
  CONSTRAINT uk_cms_block_key UNIQUE (site_id, block_key)
);
COMMENT ON TABLE cms_block IS 'CMS 区块 / 碎片';
COMMENT ON COLUMN cms_block.block_type IS 'html / image';
COMMENT ON COLUMN cms_block.content IS '已清洗的 HTML';
COMMENT ON COLUMN cms_block.cover IS 'fileId 或 URL';
COMMENT ON COLUMN cms_block.status IS '0启用 1停用';

CREATE TABLE cms_banner (
  banner_id bigint NOT NULL,
  site_id bigint NOT NULL,
  banner_group varchar(32) NOT NULL DEFAULT 'home',
  title varchar(200) DEFAULT NULL,
  image varchar(255) DEFAULT NULL,
  link_url varchar(500) DEFAULT NULL,
  start_time TIMESTAMP(3) DEFAULT NULL,
  end_time TIMESTAMP(3) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  remark varchar(500) DEFAULT NULL,
  PRIMARY KEY (banner_id)
);
COMMENT ON TABLE cms_banner IS 'CMS 轮播 / 广告位';
COMMENT ON COLUMN cms_banner.image IS 'fileId 或 URL';
COMMENT ON COLUMN cms_banner.status IS '0启用 1停用';

CREATE TABLE cms_preview_ticket (
  ticket_id bigint NOT NULL,
  ticket varchar(64) NOT NULL,
  site_id bigint NOT NULL,
  target_type varchar(16) NOT NULL,
  target_id bigint NOT NULL,
  expire_time TIMESTAMP(3) NOT NULL,
  used char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (ticket_id),
  CONSTRAINT uk_cms_preview_ticket UNIQUE (ticket)
);
COMMENT ON TABLE cms_preview_ticket IS 'CMS 草稿预览票据';
COMMENT ON COLUMN cms_preview_ticket.target_type IS 'article / page';
COMMENT ON COLUMN cms_preview_ticket.used IS '0未使用 1已使用';

-- =====================================================================
-- 内置模型播种：为已有站点补齐 article / gallery / page 三个模型。
-- 新站点由 CmsModelService.ensureBuiltIn(siteId) 懒初始化。
-- UUID_SHORT() 只在迁移里生成本地主键，不参与业务规则。
-- =====================================================================

INSERT INTO cms_model (model_id, site_id, model_key, model_name, model_type, built_in, status, sort, create_time, del_flag, version, remark) SELECT seq_lx_seed.NEXTVAL, s.site_id, 'article', '文章', 'article', '1', '0', 1, CURRENT_TIMESTAMP, '0', 0, '内置模型：文章' FROM cms_site s WHERE NOT EXISTS ( SELECT 1 FROM cms_model m WHERE m.site_id = s.site_id AND m.model_key = 'article' );

INSERT INTO cms_model (model_id, site_id, model_key, model_name, model_type, built_in, status, sort, create_time, del_flag, version, remark) SELECT seq_lx_seed.NEXTVAL, s.site_id, 'gallery', '图集', 'gallery', '1', '0', 2, CURRENT_TIMESTAMP, '0', 0, '内置模型：图集' FROM cms_site s WHERE NOT EXISTS ( SELECT 1 FROM cms_model m WHERE m.site_id = s.site_id AND m.model_key = 'gallery' );

INSERT INTO cms_model (model_id, site_id, model_key, model_name, model_type, built_in, status, sort, create_time, del_flag, version, remark) SELECT seq_lx_seed.NEXTVAL, s.site_id, 'page', '单页', 'page', '1', '0', 3, CURRENT_TIMESTAMP, '0', 0, '内置模型：单页' FROM cms_site s WHERE NOT EXISTS ( SELECT 1 FROM cms_model m WHERE m.site_id = s.site_id AND m.model_key = 'page' );

-- 文章模型：副标题、SEO 关键词 / 描述
INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'subtitle', '副标题', 'text', '0', NULL, NULL, NULL, '0', '0', 1, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'article' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'subtitle');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'seoKeywords', 'SEO 关键词', 'text', '0', NULL, NULL, NULL, '0', '0', 2, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'article' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'seoKeywords');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'seoDescription', 'SEO 描述', 'textarea', '0', NULL, NULL, NULL, '0', '0', 3, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'article' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'seoDescription');

-- 图集模型：图片列表、摄影师、拍摄日期
INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'images', '图集图片', 'images', '1', NULL, NULL, NULL, '1', '0', 1, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'gallery' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'images');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'photographer', '摄影师', 'text', '0', NULL, NULL, NULL, '0', '0', 2, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'gallery' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'photographer');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'shotAt', '拍摄日期', 'date', '0', NULL, NULL, NULL, '0', '0', 3, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'gallery' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'shotAt');

-- 单页模型：副标题、联系方式
INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'subtitle', '副标题', 'text', '0', NULL, NULL, NULL, '0', '0', 1, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'page' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'subtitle');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT seq_lx_seed.NEXTVAL, m.model_id, m.site_id, 'contact', '联系方式', 'textarea', '0', NULL, NULL, NULL, '0', '0', 2, '0', CURRENT_TIMESTAMP, '0', 0 FROM cms_model m WHERE m.model_key = 'page' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'contact');

-- 旧栏目回填文章模型；新栏目由后台选择文章 / 图集模型。
UPDATE cms_category c SET c.model_id = (SELECT m.model_id FROM cms_model m WHERE m.site_id = c.site_id AND m.model_key = 'article') WHERE c.model_id IS NULL AND EXISTS (SELECT 1 FROM cms_model m WHERE m.site_id = c.site_id AND m.model_key = 'article');

CREATE INDEX idx_cms_model_site ON cms_model (site_id, status);
CREATE INDEX idx_cms_model_field_site ON cms_model_field (site_id, model_id);
CREATE INDEX idx_cms_content_ext_site ON cms_content_ext (site_id);
CREATE INDEX idx_cms_page_site ON cms_page (site_id, status);
CREATE INDEX idx_cms_nav_site ON cms_nav (site_id, position);
CREATE INDEX idx_cms_nav_item_nav ON cms_nav_item (nav_id, parent_id);
CREATE INDEX idx_cms_nav_item_site ON cms_nav_item (site_id);
CREATE INDEX idx_cms_block_site ON cms_block (site_id, status, sort);
CREATE INDEX idx_cms_banner_group ON cms_banner (site_id, banner_group, status, sort);
CREATE INDEX idx_cms_preview_target ON cms_preview_ticket (site_id, target_type, target_id);

-- ===== V36 cms / V36__cms_model_menu.sql =====
-- =====================================================================
-- 迁移 — CMS 第三刀菜单与权限（V36）
-- =====================================================================
-- 约定
--   - 复用 CMS 3000 根菜单；新增 3056、3060~3103，避开已有 3000~3055。
--   - module_code='cms'，CMS 关闭时 AuthService 按模块过滤，菜单不下发。
--   - INSERT IGNORE：Flyway 只执行一次；手工重复导入也不会产生重复。
--   - 只给超级管理员（role_id=1）授权；普通角色由管理员在角色页勾选。
--
-- 权限码
--   platform:cms:article:preview
--   platform:cms:model:list|add|edit|remove
--   platform:cms:field:add|edit|remove
--   platform:cms:page:list|add|edit|remove|publish|offline|preview
--   platform:cms:nav:list|add|edit|remove
--   platform:cms:nav:item:add|edit|remove
--   platform:cms:block:list|add|edit|remove
--   platform:cms:banner:list|add|edit|remove
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3056, 'cms:article:preview', 3030, '预览文章', 'F', NULL, NULL, 'platform:cms:article:preview', NULL, 9, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3060, 'cms:model', 3000, '模型管理', 'C', '/cms/model', 'cms/model/index', 'platform:cms:model:list', 'component', 6, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3061, 'cms:model:add', 3060, '新增模型', 'F', NULL, NULL, 'platform:cms:model:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3062, 'cms:model:edit', 3060, '编辑模型', 'F', NULL, NULL, 'platform:cms:model:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3063, 'cms:model:remove', 3060, '删除模型', 'F', NULL, NULL, 'platform:cms:model:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3064, 'cms:field:add', 3060, '新增字段', 'F', NULL, NULL, 'platform:cms:field:add', NULL, 4, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3065, 'cms:field:edit', 3060, '编辑字段', 'F', NULL, NULL, 'platform:cms:field:edit', NULL, 5, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3066, 'cms:field:remove', 3060, '删除字段', 'F', NULL, NULL, 'platform:cms:field:remove', NULL, 6, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3070, 'cms:page', 3000, '单页管理', 'C', '/cms/page', 'cms/page/index', 'platform:cms:page:list', 'document', 7, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3071, 'cms:page:add', 3070, '新增单页', 'F', NULL, NULL, 'platform:cms:page:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3072, 'cms:page:edit', 3070, '编辑单页', 'F', NULL, NULL, 'platform:cms:page:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3073, 'cms:page:remove', 3070, '删除单页', 'F', NULL, NULL, 'platform:cms:page:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3074, 'cms:page:publish', 3070, '发布单页', 'F', NULL, NULL, 'platform:cms:page:publish', NULL, 4, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3075, 'cms:page:offline', 3070, '下线单页', 'F', NULL, NULL, 'platform:cms:page:offline', NULL, 5, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3076, 'cms:page:preview', 3070, '预览单页', 'F', NULL, NULL, 'platform:cms:page:preview', NULL, 6, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3080, 'cms:nav', 3000, '导航管理', 'C', '/cms/nav', 'cms/nav/index', 'platform:cms:nav:list', 'tree', 8, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3081, 'cms:nav:add', 3080, '新增导航', 'F', NULL, NULL, 'platform:cms:nav:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3082, 'cms:nav:edit', 3080, '编辑导航', 'F', NULL, NULL, 'platform:cms:nav:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3083, 'cms:nav:remove', 3080, '删除导航', 'F', NULL, NULL, 'platform:cms:nav:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3084, 'cms:nav:item:add', 3080, '新增导航项', 'F', NULL, NULL, 'platform:cms:nav:item:add', NULL, 4, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3085, 'cms:nav:item:edit', 3080, '编辑导航项', 'F', NULL, NULL, 'platform:cms:nav:item:edit', NULL, 5, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3086, 'cms:nav:item:remove', 3080, '删除导航项', 'F', NULL, NULL, 'platform:cms:nav:item:remove', NULL, 6, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3090, 'cms:block', 3000, '区块管理', 'C', '/cms/block', 'cms/block/index', 'platform:cms:block:list', 'color', 9, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3091, 'cms:block:add', 3090, '新增区块', 'F', NULL, NULL, 'platform:cms:block:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3092, 'cms:block:edit', 3090, '编辑区块', 'F', NULL, NULL, 'platform:cms:block:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3093, 'cms:block:remove', 3090, '删除区块', 'F', NULL, NULL, 'platform:cms:block:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3100, 'cms:banner', 3000, '轮播管理', 'C', '/cms/banner', 'cms/banner/index', 'platform:cms:banner:list', 'picture', 10, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3101, 'cms:banner:add', 3100, '新增轮播', 'F', NULL, NULL, 'platform:cms:banner:add', NULL, 1, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3102, 'cms:banner:edit', 3100, '编辑轮播', 'F', NULL, NULL, 'platform:cms:banner:edit', NULL, 2, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3103, 'cms:banner:remove', 3100, '删除轮播', 'F', NULL, NULL, 'platform:cms:banner:remove', NULL, 3, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, menu_id FROM sys_menu WHERE module_code = 'cms';

-- ===== V37 cms / V37__cms_template_theme.sql =====
-- =====================================================================
-- 迁移 37：CMS 第四刀 —— 站点主题、模板编码与模板预览（V37）
-- =====================================================================
-- 约定
--   - 模板编码是稳定契约：list.* / detail.* / page.*，未知编码由门户回退默认版式；
--   - 站点主题只影响门户 CSS 变量，不影响接口字段与 URL；
--   - 预览票据增加 template：后台可按指定模板打开预览，空值沿用目标自身模板；
--   - 不改历史迁移，V20~V24、V35、V36 保持原样。
-- =====================================================================

ALTER TABLE cms_site ADD (theme VARCHAR(32) NOT NULL DEFAULT 'default');
COMMENT ON COLUMN cms_site.theme IS '门户主题编码：default / magazine / minimal';

ALTER TABLE cms_preview_ticket ADD (template VARCHAR(64) NULL);
COMMENT ON COLUMN cms_preview_ticket.template IS '预览时覆盖的模板编码；空值沿用目标自身模板';

ALTER TABLE cms_category MODIFY (template VARCHAR(100) NULL);
COMMENT ON COLUMN cms_category.template IS '列表模板编码：list.default / list.news / list.gallery；空值回退默认版式';

ALTER TABLE cms_page MODIFY (template VARCHAR(100) NULL);
COMMENT ON COLUMN cms_page.template IS '单页模板编码：page.default / page.about；空值回退默认版式';

-- ===== V38 cms / V38__cms_category_preview_menu.sql =====
-- =====================================================================
-- 迁移 38：CMS 第四刀按钮权限（V38）
-- =====================================================================
-- 约定
--   - 复用 CMS 3000 根菜单与 3020 栏目管理，不新增菜单节点；
--   - 只新增一个按钮：栏目模板预览（3024）；
--   - INSERT IGNORE：Flyway 只执行一次，手工重复导入也不会产生重复；
--   - 只给超级管理员（role_id=1）授权；普通角色由管理员在角色页勾选。
--
-- 权限码
--   platform:cms:category:preview
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (3024, 'cms:category:preview', 3020, '预览模板', 'F', NULL, NULL, 'platform:cms:category:preview', NULL, 4, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_role_menu (role_id, menu_id) VALUES (1, 3024);

-- ===== V39 i18n / V39__i18n_schema.sql =====
-- =====================================================================
-- 迁移 — 多语言语言包（V39）
-- =====================================================================
-- 范围
--   1. i18n_language     平台语言定义
--   2. i18n_key          翻译键 / 默认值
--   3. i18n_value        译文（平台 tenant_id=0，租户覆盖留位）
--   4. i18n_pack         语言包版本 / 校验和 / 发布快照
--   5. i18n_missing_log  缺失翻译记录
--
-- 约定
--   - 表前缀统一 i18n_；模块关闭时本目录不参与 Flyway，表不创建。
--   - 主键由应用侧雪花 ID 生成；种子数据使用固定小 ID，避免重复导入。
--   - 时间由应用填充，不依赖 current_timestamp / on update。
--   - 不建跨模块外键；key_id 由应用保证存在。
--   - i18n_pack.snapshot_json 是 v1.4 为实现“可回滚”新增的字段：
--     发布时保存译文快照，回滚时按快照恢复 i18n_value。
-- =====================================================================

CREATE TABLE i18n_language (
  language_id bigint NOT NULL,
  language_code varchar(16) NOT NULL,
  language_name varchar(64) NOT NULL,
  native_name varchar(64) NOT NULL,
  locale varchar(32) NOT NULL,
  direction varchar(8) NOT NULL DEFAULT 'ltr',
  is_default smallint NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  sort int NOT NULL DEFAULT 0,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (language_id),
  CONSTRAINT uk_i18n_language_code UNIQUE (language_code)
);
COMMENT ON TABLE i18n_language IS '平台语言定义';
COMMENT ON COLUMN i18n_language.language_code IS 'BCP 47，例如 zh-CN';
COMMENT ON COLUMN i18n_language.direction IS 'ltr / rtl';
COMMENT ON COLUMN i18n_language.is_default IS '1=平台默认语言';
COMMENT ON COLUMN i18n_language.status IS '0 启用 / 1 停用';

CREATE TABLE i18n_key (
  key_id bigint NOT NULL,
  namespace varchar(64) NOT NULL,
  key_code varchar(255) NOT NULL,
  default_value varchar(2000) DEFAULT NULL,
  module_code varchar(64) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  remark varchar(500) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (key_id),
  CONSTRAINT uk_i18n_key UNIQUE (namespace, key_code)
);
COMMENT ON TABLE i18n_key IS '翻译键';
COMMENT ON COLUMN i18n_key.namespace IS 'common / error / valid / cms ...';
COMMENT ON COLUMN i18n_key.key_code IS '完整语言包键，例如 error.2001';
COMMENT ON COLUMN i18n_key.default_value IS '默认语言文案，缺译文时兜底';
COMMENT ON COLUMN i18n_key.status IS '0 启用 / 1 停用（废弃键保留）';

CREATE TABLE i18n_value (
  value_id bigint NOT NULL,
  key_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  language_code varchar(16) NOT NULL,
  value_text CLOB,
  review_status char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 1,
  translated_by bigint DEFAULT NULL,
  translated_at TIMESTAMP(3) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (value_id),
  CONSTRAINT uk_i18n_value UNIQUE (key_id, tenant_id, language_code)
);
COMMENT ON TABLE i18n_value IS '翻译值';
COMMENT ON COLUMN i18n_value.tenant_id IS '0=平台；租户覆盖留位';
COMMENT ON COLUMN i18n_value.review_status IS '0 草稿 / 1 已发布';

CREATE TABLE i18n_pack (
  pack_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  language_code varchar(16) NOT NULL,
  namespace varchar(64) NOT NULL,
  version int NOT NULL,
  checksum varchar(64) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  snapshot_json CLOB,
  published_by bigint DEFAULT NULL,
  published_at TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (pack_id),
  CONSTRAINT uk_i18n_pack UNIQUE (tenant_id, language_code, namespace, version)
);
COMMENT ON TABLE i18n_pack IS '语言包版本';
COMMENT ON COLUMN i18n_pack.status IS '0 草稿/历史 / 1 当前发布 / 2 已废弃';
COMMENT ON COLUMN i18n_pack.snapshot_json IS '发布时译文快照 {keyId:valueText}，用于回滚';

CREATE TABLE i18n_missing_log (
  log_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  language_code varchar(16) NOT NULL,
  namespace varchar(64) NOT NULL,
  key_code varchar(255) NOT NULL,
  hit_count bigint NOT NULL DEFAULT 1,
  first_seen TIMESTAMP(3) NOT NULL,
  last_seen TIMESTAMP(3) NOT NULL,
  sample_locale varchar(64) DEFAULT NULL,
  PRIMARY KEY (log_id),
  CONSTRAINT uk_i18n_missing UNIQUE (tenant_id, language_code, namespace, key_code)
);
COMMENT ON TABLE i18n_missing_log IS '缺失翻译记录';

-- 平台语言种子：中文默认，英文启用；后续由后台语言管理维护
INSERT INTO i18n_language (language_id, language_code, language_name, native_name, locale, direction, is_default, status, sort, create_time) VALUES (1, 'zh-CN', '简体中文', '简体中文', 'zh_CN', 'ltr', 1, '0', 1, CURRENT_TIMESTAMP);
INSERT INTO i18n_language (language_id, language_code, language_name, native_name, locale, direction, is_default, status, sort, create_time) VALUES (2, 'en-US', 'English', 'English', 'en_US', 'ltr', 0, '0', 2, CURRENT_TIMESTAMP);

CREATE INDEX idx_i18n_language_sort ON i18n_language (status, sort);
CREATE INDEX idx_i18n_key_code ON i18n_key (key_code);
CREATE INDEX idx_i18n_key_module ON i18n_key (module_code);
CREATE INDEX idx_i18n_value_lang ON i18n_value (tenant_id, language_code, review_status);
CREATE INDEX idx_i18n_value_key ON i18n_value (key_id);
CREATE INDEX idx_i18n_pack_current ON i18n_pack (tenant_id, language_code, namespace, status);
CREATE INDEX idx_i18n_missing_last ON i18n_missing_log (tenant_id, language_code, last_seen);

-- ===== V40 i18n / V40__i18n_menu.sql =====
-- =====================================================================
-- 迁移 — 多语言菜单与权限（V40）
-- =====================================================================
-- 约定
--   - 使用空闲的 5000 段，避开 system / file / cms / member。
--   - module_code='i18n'，模块关闭时 AuthService 按模块过滤，菜单不下发。
--   - INSERT IGNORE：Flyway 只执行一次；手工重复导入也不会产生重复。
--   - 只给超级管理员（role_id=1）授权；普通角色由管理员在角色页勾选。
--
-- 权限码
--   platform:i18n:language:list|add|edit|remove|status
--   platform:i18n:key:list|add|edit|remove
--   platform:i18n:value:batch
--   platform:i18n:import|export|coverage|missing
--   platform:i18n:pack:list|publish|rollback
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5000, 'i18n', 0, '多语言', 'M', '/i18n', NULL, NULL, 'language', 6, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5010, 'i18n:language', 5000, '语言管理', 'C', '/i18n/language', 'i18n/language/index', 'platform:i18n:language:list', 'language', 1, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5011, 'i18n:language:add', 5010, '新增语言', 'F', NULL, NULL, 'platform:i18n:language:add', NULL, 1, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5012, 'i18n:language:edit', 5010, '编辑语言', 'F', NULL, NULL, 'platform:i18n:language:edit', NULL, 2, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5013, 'i18n:language:remove', 5010, '删除语言', 'F', NULL, NULL, 'platform:i18n:language:remove', NULL, 3, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5014, 'i18n:language:status', 5010, '启停语言', 'F', NULL, NULL, 'platform:i18n:language:status', NULL, 4, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5020, 'i18n:translation', 5000, '翻译维护', 'C', '/i18n/translation','i18n/translation/index','platform:i18n:key:list', 'edit', 2, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5021, 'i18n:key:add', 5020, '新增翻译键', 'F', NULL, NULL, 'platform:i18n:key:add', NULL, 1, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5022, 'i18n:key:edit', 5020, '编辑翻译键', 'F', NULL, NULL, 'platform:i18n:key:edit', NULL, 2, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5023, 'i18n:key:remove', 5020, '删除翻译键', 'F', NULL, NULL, 'platform:i18n:key:remove', NULL, 3, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5024, 'i18n:value:batch', 5020, '批量保存译文','F', NULL, NULL, 'platform:i18n:value:batch', NULL, 4, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5025, 'i18n:import', 5020, '导入译文', 'F', NULL, NULL, 'platform:i18n:import', NULL, 5, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5026, 'i18n:export', 5020, '导出译文', 'F', NULL, NULL, 'platform:i18n:export', NULL, 6, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5027, 'i18n:coverage', 5020, '翻译覆盖率', 'F', NULL, NULL, 'platform:i18n:coverage', NULL, 7, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5028, 'i18n:missing', 5020, '缺失记录', 'F', NULL, NULL, 'platform:i18n:missing', NULL, 8, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5030, 'i18n:pack', 5000, '语言包', 'C', '/i18n/pack', 'i18n/pack/index', 'platform:i18n:pack:list', 'component', 3, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5031, 'i18n:pack:publish', 5030, '发布语言包', 'F', NULL, NULL, 'platform:i18n:pack:publish', NULL, 1, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (5032, 'i18n:pack:rollback', 5030, '回滚语言包', 'F', NULL, NULL, 'platform:i18n:pack:rollback', NULL, 2, '0', '0', 'i18n', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, menu_id FROM sys_menu WHERE module_code = 'i18n';

-- ===== V41 i18n / V41__i18n_seed_messages.sql =====
-- =====================================================================
-- 迁移 — 多语言种子（V41）
-- =====================================================================
-- 由 .local/gen-i18n-seed.mjs 从后端 messages*.properties 生成，勿手改。
-- 键数量：348；中英文译文行：696。
-- 默认值取中文；中英文都标记为已发布，保证首次启动 DB > 资源包。
-- =====================================================================

-- 翻译键
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (1, 'cms', 'cms.article.notfound', '文章不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (2, 'cms', 'cms.banner.notfound', '轮播不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (3, 'cms', 'cms.banner.time.invalid', '结束时间必须晚于开始时间', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (4, 'cms', 'cms.block.key.duplicate', '区块标识已存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (5, 'cms', 'cms.block.notfound', '区块不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (6, 'cms', 'cms.block.type.invalid', '区块类型只支持 html / image', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (7, 'cms', 'cms.category.notfound', '栏目不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (8, 'cms', 'cms.field.invalid', '{0}格式不正确', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (9, 'cms', 'cms.field.key.duplicate', '字段标识已存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (10, 'cms', 'cms.field.notfound', '模型字段不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (11, 'cms', 'cms.field.options.required', '单选 / 多选字段必须配置选项', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (12, 'cms', 'cms.field.required', '{0}不能为空', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (13, 'cms', 'cms.field.type.invalid', '字段类型不支持', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (14, 'cms', 'cms.model.builtin.undeletable', '内置模型不能删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (15, 'cms', 'cms.model.invalid', '内容模型不存在或不属于当前站点', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (16, 'cms', 'cms.model.key.duplicate', '模型标识已存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (17, 'cms', 'cms.model.notfound', '内容模型不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (18, 'cms', 'cms.model.referenced', '模型已被栏目、单页或内容字段引用，无法删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (19, 'cms', 'cms.model.type.invalid', '模型类型只支持 article / gallery / page', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (20, 'cms', 'cms.nav.item.haschildren', '请先删除下级导航项', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (21, 'cms', 'cms.nav.item.notfound', '导航项不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (22, 'cms', 'cms.nav.key.duplicate', '导航标识已存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (23, 'cms', 'cms.nav.notfound', '导航不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (24, 'cms', 'cms.nav.parent.invalid', '上级导航项不合法', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (25, 'cms', 'cms.nav.target.invalid', '导航项目标不存在或不属于当前站点', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (26, 'cms', 'cms.nav.url.required', '外链导航项必须填写地址', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (27, 'cms', 'cms.page.key.duplicate', '单页标识已存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (28, 'cms', 'cms.page.notfound', '单页不存在', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (29, 'cms', 'cms.page.referenced', '单页已被导航项引用，请先移除引用', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (30, 'cms', 'cms.preview.target.missing', '预览目标类型不支持', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (31, 'cms', 'cms.preview.template.invalid', '预览模板与目标类型不匹配', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (32, 'cms', 'cms.preview.ticket.invalid', '预览票据无效、已过期或已使用', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (33, 'cms', 'cms.site.delete.banners', '站点下还有轮播，不能删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (34, 'cms', 'cms.site.delete.blocks', '站点下还有区块，不能删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (35, 'cms', 'cms.site.delete.models', '站点下还有自定义模型，不能删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (36, 'cms', 'cms.site.delete.navs', '站点下还有导航，不能删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (37, 'cms', 'cms.site.delete.pages', '站点下还有单页，不能删除', 'cms', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (38, 'common', 'common.listSeparator', '；', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (39, 'error', 'error.0', '操作成功', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (40, 'error', 'error.1000', '操作失败', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (41, 'error', 'error.1001', '请求参数不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (42, 'error', 'error.1001.member.agreement', '请先阅读并同意用户协议', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (43, 'error', 'error.1001.member.channelDevMissing', '开发消息通道未装配', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (44, 'error', 'error.1001.member.channelDisabled', '通道已停用，请先启用再测试发送', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (45, 'error', 'error.1001.member.channelProdUnavailable', '生产通道尚未实现，请先部署 MemberSmsSender / MemberEmailSender', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (46, 'error', 'error.1001.member.contactChannelUnavailable', '验证码发送失败，请稍后重试或联系管理员', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (47, 'error', 'error.1001.member.contactCodeExpired', '换绑验证码已过期，请重新获取', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (48, 'error', 'error.1001.member.contactCodeInvalid', '换绑验证码不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (49, 'error', 'error.1001.member.contactCodeMismatch', '验证码与当前填写的新联系方式不一致，请重新获取', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (50, 'error', 'error.1001.member.contactUnchanged', '新联系方式与当前一致，请更换后再试', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (51, 'error', 'error.1001.member.emailExists', '该邮箱已被使用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (52, 'error', 'error.1001.member.emailRequired', '注册必须填写邮箱', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (53, 'error', 'error.1001.member.mergeSame', '不能把账号合并到自身', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (54, 'error', 'error.1001.member.mergeTargetDisabled', '目标会员不存在或已停用，请先启用目标账号', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (55, 'error', 'error.1001.member.mobileExists', '该手机号已被使用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (56, 'error', 'error.1001.member.mobileRequired', '注册必须填写手机号', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (57, 'error', 'error.1001.member.oauthAlreadyBound', '当前会员已绑定该平台，请先在个人中心解绑', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (58, 'error', 'error.1001.member.oauthBindConflict', '该第三方账号已绑定其他会员，请更换账号或先解绑', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (59, 'error', 'error.1001.member.oauthBindTargetMismatch', '当前登录会员与待绑定账号不一致，请登录原账号后再绑定', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (60, 'error', 'error.1001.member.oauthBindTicketInvalid', '绑定凭证无效或已过期，请重新发起第三方登录', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (61, 'error', 'error.1001.member.oauthCodeRequired', '授权码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (62, 'error', 'error.1001.member.oauthExtraJson', '扩展参数必须是合法的 JSON', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (63, 'error', 'error.1001.member.oauthLastLoginMethod', '当前账号尚未设置密码，解绑后可能无法登录；请先设置密码', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (64, 'error', 'error.1001.member.oauthMiniOnly', '该平台不支持小程序登录接口，请从门户发起授权', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (65, 'error', 'error.1001.member.oauthNotBound', '该第三方账号尚未绑定会员，请先用账号密码登录后在个人中心绑定', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (66, 'error', 'error.1001.member.oauthNotConfigured', '该第三方登录平台尚未配置完成，请联系管理员', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (67, 'error', 'error.1001.member.oauthTicketInvalid', '登录凭证无效或已过期，请重新发起第三方登录', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (68, 'error', 'error.1001.member.passwordAlreadySet', '账号已设置密码，请使用修改密码', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (69, 'error', 'error.1001.member.passwordSetRequired', '该账号尚未设置密码，请先使用第三方登录后在个人中心设置', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (70, 'error', 'error.1001.member.resetCodeExpired', '验证码已过期，请重新获取', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (71, 'error', 'error.1001.member.resetCodeInvalid', '验证码不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (72, 'error', 'error.1001.member.sex', '性别取值不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (73, 'error', 'error.1001.member.status', '会员状态只能是启用或停用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (74, 'error', 'error.1001.member.usernameExists', '该用户名已被使用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (75, 'error', 'error.1001.member.usernameFormat', '用户名不能包含 @，也不能全部为数字', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (76, 'error', 'error.1001.nickname', '昵称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (77, 'error', 'error.1001.samePassword', '新密码不能与原密码相同', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (78, 'error', 'error.1002', '未登录或登录已过期', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (79, 'error', 'error.1003', '没有权限执行该操作', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (80, 'error', 'error.1003.member.commentDisabled', '评论功能已关闭，请先在会员设置中开启', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);

INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (81, 'error', 'error.1003.member.disabled', '会员功能已关闭，请先在系统参数中开启', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (82, 'error', 'error.1003.member.oauthDisabled', '第三方登录已关闭，请先在会员设置中开启', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (83, 'error', 'error.1003.member.oauthProviderDisabled', '第三方登录平台「{0}」已停用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (84, 'error', 'error.1004', '资源不存在', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (85, 'error', 'error.1004.member', '会员不存在或已被删除', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (86, 'error', 'error.1004.member.channel', '消息通道配置不存在', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (87, 'error', 'error.1004.member.comment', '评论不存在或已被删除', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (88, 'error', 'error.1004.member.oauthBinding', '第三方账号绑定不存在', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (89, 'error', 'error.1004.member.oauthProvider', '第三方登录平台不存在', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (90, 'error', 'error.1005', '请求方法不支持', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (91, 'error', 'error.1005.method', '不支持的请求方法：{0}', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (92, 'error', 'error.1006', '请求过于频繁，请稍后再试', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (93, 'error', 'error.1006.rateLimit', '操作过于频繁，请 {0} 分钟后再试', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (94, 'error', 'error.2001', '用户名或密码错误', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (95, 'error', 'error.2002', '账号已被停用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (96, 'error', 'error.2003', '验证码错误或已过期', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (97, 'error', 'error.2003.attempts', '验证码错误次数过多，请重新获取', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (98, 'error', 'error.2004', '账号已被锁定，请稍后再试', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (99, 'error', 'error.2004.failures', '密码错误次数过多，账号已锁定 {0} 分钟', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (100, 'error', 'error.2004.locked', '账号已锁定，请 {0} 分钟后再试', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (101, 'error', 'error.2005', '原密码不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (102, 'error', 'error.2006', '账号尚未设置登录密码', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (103, 'error', 'error.2006.passwordNotSet', '该账号通过第三方登录创建，尚未设置登录密码。请使用已绑定的第三方账号登录，并在个人中心设置密码', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (104, 'error', 'error.3001', '文件上传失败', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (105, 'error', 'error.3002', '文件类型不允许', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (106, 'error', 'error.3003', '文件超过大小限制', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (107, 'error', 'error.3004', '文件不存在', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (108, 'error', 'error.9000', '系统内部错误', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (109, 'i18n', 'i18n.import.empty', '导入文件为空', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (110, 'i18n', 'i18n.import.format', 'CSV 格式错误：{0}', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (111, 'i18n', 'i18n.import.language.unknown', '未知语言：{0}', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (112, 'i18n', 'i18n.import.placeholder.mismatch', '第 {0} 行占位符不一致', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (113, 'i18n', 'i18n.key.code.duplicate', '翻译键已存在', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (114, 'i18n', 'i18n.key.inuse', '该翻译键已有译文，请停用而不是删除', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (115, 'i18n', 'i18n.key.notfound', '翻译键不存在', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (116, 'i18n', 'i18n.language.code.duplicate', '语言编码已存在', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (117, 'i18n', 'i18n.language.code.invalid', '语言编码不合法，请使用 BCP 47 格式，例如 zh-CN', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (118, 'i18n', 'i18n.language.default.locked', '默认语言不能停用', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (119, 'i18n', 'i18n.language.inuse', '该语言已有译文或语言包，不能删除', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (120, 'i18n', 'i18n.language.notfound', '语言不存在', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (121, 'i18n', 'i18n.pack.empty', '没有可发布的译文', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (122, 'i18n', 'i18n.pack.notfound', '语言包版本不存在', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (123, 'i18n', 'i18n.pack.snapshot.invalid', '语言包快照损坏，无法回滚', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (124, 'i18n', 'i18n.value.language.disabled', '目标语言未启用', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (125, 'i18n', 'i18n.value.placeholder.mismatch', '占位符与默认文案不一致', 'i18n', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (126, 'monitor', 'monitor.cache.duration.days', '{0} 天', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (127, 'monitor', 'monitor.cache.duration.hours', '{0} 小时', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (128, 'monitor', 'monitor.cache.duration.minutes', '{0} 分', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (129, 'monitor', 'monitor.cache.duration.zero', '0 秒', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (130, 'monitor', 'monitor.cache.note.local', '当前未启用 Redis：验证码与会话保存在本机内存，以下为 Caffeine 统计。多实例部署请把 lx.redis.enabled 改为 true。', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (131, 'monitor', 'monitor.cache.note.redis', '已启用 Redis：以下为 INFO 摘要与验证码 Key 统计。', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (132, 'monitor', 'monitor.cache.note.redisFailed', '已启用 Redis，但本次读取失败，已降级展示验证码存储统计。', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (133, 'monitor', 'monitor.cache.note.redisNoTemplate', '已启用 Redis，但容器里没有 StringRedisTemplate，已降级展示验证码存储统计。', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (134, 'monitor', 'monitor.cache.warning.noTemplate', '未找到 StringRedisTemplate，请检查 spring-boot-starter-data-redis 依赖', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (135, 'monitor', 'monitor.cache.warning.redisError', 'Redis 读取失败: {0}', 'monitor', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (136, 'valid', 'valid.avatar.max', '头像地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (137, 'valid', 'valid.cms.article.author.max', '作者署名不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (138, 'valid', 'valid.cms.article.schedule.required', '请选择定时发布时间', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (139, 'valid', 'valid.cms.article.source.max', '来源不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (140, 'valid', 'valid.cms.article.summary.max', '摘要不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (141, 'valid', 'valid.cms.article.title.max', '文章标题不能超过 200 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (142, 'valid', 'valid.cms.article.title.required', '文章标题不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (143, 'valid', 'valid.cms.banner.group.max', '轮播分组不能超过 32 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (144, 'valid', 'valid.cms.banner.group.required', '轮播分组不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (145, 'valid', 'valid.cms.banner.image.max', '轮播图片地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (146, 'valid', 'valid.cms.banner.link.max', '跳转地址不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (147, 'valid', 'valid.cms.banner.title.max', '轮播标题不能超过 200 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (148, 'valid', 'valid.cms.block.key.max', '区块标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (149, 'valid', 'valid.cms.block.key.required', '区块标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (150, 'valid', 'valid.cms.block.name.max', '区块名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (151, 'valid', 'valid.cms.block.name.required', '区块名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (152, 'valid', 'valid.cms.block.type', '请选择区块类型', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (153, 'valid', 'valid.cms.category.key.max', '栏目标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (154, 'valid', 'valid.cms.category.key.required', '栏目标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (155, 'valid', 'valid.cms.category.name.max', '栏目名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (156, 'valid', 'valid.cms.category.name.required', '栏目名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (157, 'valid', 'valid.cms.category.required', '请选择栏目', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (158, 'valid', 'valid.cms.category.template', '栏目模板不在白名单内', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (159, 'valid', 'valid.cms.cover.max', '封面地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (160, 'valid', 'valid.cms.field.default.max', '默认值不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);

INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (161, 'valid', 'valid.cms.field.key.max', '字段标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (162, 'valid', 'valid.cms.field.key.required', '字段标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (163, 'valid', 'valid.cms.field.name.max', '字段名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (164, 'valid', 'valid.cms.field.name.required', '字段名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (165, 'valid', 'valid.cms.field.options.max', '选项配置不能超过 4000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (166, 'valid', 'valid.cms.field.type', '请选择字段类型', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (167, 'valid', 'valid.cms.field.validation.max', '校验配置不能超过 1000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (168, 'valid', 'valid.cms.icon.max', '图标标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (169, 'valid', 'valid.cms.logo.max', 'Logo 地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (170, 'valid', 'valid.cms.model.key.max', '模型标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (171, 'valid', 'valid.cms.model.key.required', '模型标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (172, 'valid', 'valid.cms.model.name.max', '模型名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (173, 'valid', 'valid.cms.model.name.required', '模型名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (174, 'valid', 'valid.cms.model.required', '请选择内容模型', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (175, 'valid', 'valid.cms.model.type', '请选择模型类型', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (176, 'valid', 'valid.cms.nav.item.name.max', '导航项名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (177, 'valid', 'valid.cms.nav.item.name.required', '导航项名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (178, 'valid', 'valid.cms.nav.item.target.type', '请选择导航项目标类型', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (179, 'valid', 'valid.cms.nav.item.url.max', '导航项地址不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (180, 'valid', 'valid.cms.nav.key.max', '导航标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (181, 'valid', 'valid.cms.nav.key.required', '导航标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (182, 'valid', 'valid.cms.nav.name.max', '导航名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (183, 'valid', 'valid.cms.nav.name.required', '导航名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (184, 'valid', 'valid.cms.nav.position', '请选择导航位置', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (185, 'valid', 'valid.cms.nav.required', '请选择导航', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (186, 'valid', 'valid.cms.page.key.max', '单页标识不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (187, 'valid', 'valid.cms.page.key.required', '单页标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (188, 'valid', 'valid.cms.page.name.max', '单页名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (189, 'valid', 'valid.cms.page.name.required', '单页名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (190, 'valid', 'valid.cms.page.template', '单页模板不在白名单内', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (191, 'valid', 'valid.cms.path.max', '栏目路径不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (192, 'valid', 'valid.cms.seo.description.max', 'SEO 描述不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (193, 'valid', 'valid.cms.seo.keywords.max', 'SEO 关键词不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (194, 'valid', 'valid.cms.seo.title.max', 'SEO 标题不能超过 200 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (195, 'valid', 'valid.cms.site.domain.max', '绑定域名不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (196, 'valid', 'valid.cms.site.key.max', '站点标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (197, 'valid', 'valid.cms.site.key.required', '站点标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (198, 'valid', 'valid.cms.site.name.max', '站点名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (199, 'valid', 'valid.cms.site.name.required', '站点名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (200, 'valid', 'valid.cms.site.required', '请选择站点', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (201, 'valid', 'valid.cms.site.theme', '门户主题不在白名单内', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (202, 'valid', 'valid.cms.site.theme.max', '门户主题编码不能超过 32 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (203, 'valid', 'valid.cms.slug.max', 'URL 片段不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (204, 'valid', 'valid.cms.source.url.max', '来源地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (205, 'valid', 'valid.cms.tag.key.max', '标签标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (206, 'valid', 'valid.cms.tag.key.required', '标签标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (207, 'valid', 'valid.cms.tag.name.max', '标签名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (208, 'valid', 'valid.cms.tag.name.required', '标签名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (209, 'valid', 'valid.cms.template.max', '模板标识不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (210, 'valid', 'valid.comment.content.max', '评论内容不能超过 1000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (211, 'valid', 'valid.comment.content.required', '评论内容不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (212, 'valid', 'valid.config.id.required', '参数 ID 不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (213, 'valid', 'valid.config.items.required', '至少提交一个参数', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (214, 'valid', 'valid.config.key.max', '参数键名不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (215, 'valid', 'valid.config.key.required', '参数键名不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (216, 'valid', 'valid.config.name.max', '参数名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (217, 'valid', 'valid.config.name.required', '参数名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (218, 'valid', 'valid.config.options.max', '控件选项不能超过 1000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (219, 'valid', 'valid.config.type.max', '控件类型不能超过 20 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (220, 'valid', 'valid.config.value.max', '参数键值不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (221, 'valid', 'valid.config.value.required', '参数键值不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (222, 'valid', 'valid.dept.name.max', '部门名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (223, 'valid', 'valid.dept.name.required', '部门名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (224, 'valid', 'valid.dictData.label.max', '字典标签不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (225, 'valid', 'valid.dictData.label.required', '字典标签不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (226, 'valid', 'valid.dictData.type.max', '字典类型不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (227, 'valid', 'valid.dictData.type.required', '字典类型不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (228, 'valid', 'valid.dictData.value.max', '字典键值不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (229, 'valid', 'valid.dictData.value.required', '字典键值不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (230, 'valid', 'valid.dictType.name.max', '字典名称不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (231, 'valid', 'valid.dictType.name.required', '字典名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (232, 'valid', 'valid.dictType.type.max', '字典类型编码不能超过 100 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (233, 'valid', 'valid.dictType.type.required', '字典类型编码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (234, 'valid', 'valid.email.format', '邮箱格式不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (235, 'valid', 'valid.email.max', '邮箱不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (236, 'valid', 'valid.file.name.max', '名称长度不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (237, 'valid', 'valid.file.name.required', '文件名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (238, 'valid', 'valid.gen.tables.max', '一次最多导入 50 张表', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (239, 'valid', 'valid.gen.tables.required', '请至少选择一张表', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (240, 'valid', 'valid.i18n.key.code.max', '翻译键不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);

INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (241, 'valid', 'valid.i18n.key.code.required', '翻译键不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (242, 'valid', 'valid.i18n.key.default.max', '默认文案不能超过 2000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (243, 'valid', 'valid.i18n.key.namespace.required', '命名空间不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (244, 'valid', 'valid.i18n.language.code.max', '语言编码不能超过 16 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (245, 'valid', 'valid.i18n.language.code.required', '语言编码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (246, 'valid', 'valid.i18n.language.name.max', '语言名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (247, 'valid', 'valid.i18n.language.name.required', '语言名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (248, 'valid', 'valid.i18n.value.text.max', '译文不能超过 2000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (249, 'valid', 'valid.job.cron.max', 'Cron 表达式不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (250, 'valid', 'valid.job.cron.required', 'Cron 表达式不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (251, 'valid', 'valid.job.group.max', '任务分组不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (252, 'valid', 'valid.job.invokeTarget.max', '执行器不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (253, 'valid', 'valid.job.invokeTarget.required', '执行器不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (254, 'valid', 'valid.job.name.max', '任务名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (255, 'valid', 'valid.job.name.required', '任务名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (256, 'valid', 'valid.login.captchaCode.max', '验证码长度不能超过 8 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (257, 'valid', 'valid.login.captchaKey.max', '验证码标识长度不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (258, 'valid', 'valid.login.password.max', '密码长度不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (259, 'valid', 'valid.login.password.required', '密码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (260, 'valid', 'valid.login.username.max', '用户名长度不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (261, 'valid', 'valid.member.account.max', '账号不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (262, 'valid', 'valid.member.account.required', '账号不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (263, 'valid', 'valid.member.captcha.scene', '验证码场景只能是 login / register / reset', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (264, 'valid', 'valid.member.channel.accessKey.max', 'AccessKey 不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (265, 'valid', 'valid.member.channel.accessSecret.max', 'AccessSecret 不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (266, 'valid', 'valid.member.channel.email', '邮箱格式不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (267, 'valid', 'valid.member.channel.endpoint.max', '服务商地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (268, 'valid', 'valid.member.channel.mobile', '手机号格式不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (269, 'valid', 'valid.member.channel.mode', '通道模式只能是 dev 或 prod', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (270, 'valid', 'valid.member.channel.mode.required', '通道模式不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (271, 'valid', 'valid.member.channel.provider.max', '服务商标识不能超过 32 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (272, 'valid', 'valid.member.channel.remark.max', '备注不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (273, 'valid', 'valid.member.channel.sender.max', '发送方标识不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (274, 'valid', 'valid.member.channel.signName.max', '短信签名不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (275, 'valid', 'valid.member.channel.status', '通道状态只能是 0（启用）或 1（停用）', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (276, 'valid', 'valid.member.channel.status.required', '通道状态不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (277, 'valid', 'valid.member.channel.target.max', '测试目标不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (278, 'valid', 'valid.member.channel.targetRequired', '请填写测试接收的手机号或邮箱', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (279, 'valid', 'valid.member.channel.templateCode.max', '模板编码不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (280, 'valid', 'valid.member.channel.type', '不支持的通道类型', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (281, 'valid', 'valid.member.contact.code.max', '换绑验证码不能超过 16 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (282, 'valid', 'valid.member.contact.code.required', '换绑验证码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (283, 'valid', 'valid.member.contact.email', '邮箱格式不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (284, 'valid', 'valid.member.contact.mobile', '手机号格式不正确', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (285, 'valid', 'valid.member.contact.passwordRequired', '请先输入当前登录密码', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (286, 'valid', 'valid.member.contact.type', '联系方式类型只能是 mobile 或 email', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (287, 'valid', 'valid.member.contact.type.required', '联系方式类型不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (288, 'valid', 'valid.member.contact.value.max', '新联系方式不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (289, 'valid', 'valid.member.contact.value.required', '请输入新的手机号或邮箱', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (290, 'valid', 'valid.member.level.invalid', '会员等级不存在或已停用', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (291, 'valid', 'valid.member.level.required', '请选择会员等级', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (292, 'valid', 'valid.member.merge.source.required', '请选择要停用的旧账号', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (293, 'valid', 'valid.member.merge.target.required', '请选择要保留的目标账号', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (294, 'valid', 'valid.member.oauth.authorizeUrl.max', '授权端点不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (295, 'valid', 'valid.member.oauth.clientId.max', 'ClientId 不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (296, 'valid', 'valid.member.oauth.clientSecret.max', 'ClientSecret 不能超过 4000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (297, 'valid', 'valid.member.oauth.code.max', '授权码长度不能超过 512 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (298, 'valid', 'valid.member.oauth.code.required', '授权码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (299, 'valid', 'valid.member.oauth.displayName.max', '平台名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (300, 'valid', 'valid.member.oauth.extraJson.max', '扩展参数不能超过 2000 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (301, 'valid', 'valid.member.oauth.provider.max', '平台标识不能超过 32 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (302, 'valid', 'valid.member.oauth.provider.required', '平台标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (303, 'valid', 'valid.member.oauth.redirectUri.max', '回调地址不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (304, 'valid', 'valid.member.oauth.remark.max', '备注不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (305, 'valid', 'valid.member.oauth.scope.max', 'Scope 不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (306, 'valid', 'valid.member.oauth.status', '平台状态只能是 0（启用）或 1（停用）', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (307, 'valid', 'valid.member.oauth.ticket.max', '登录凭证长度不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (308, 'valid', 'valid.member.oauth.ticket.required', '登录凭证不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (309, 'valid', 'valid.member.oauth.tokenUrl.max', 'Token 端点不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (310, 'valid', 'valid.member.oauth.userInfoUrl.max', '用户信息端点不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (311, 'valid', 'valid.member.reset.code.max', '验证码不能超过 16 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (312, 'valid', 'valid.member.reset.code.required', '验证码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (313, 'valid', 'valid.member.status', '会员状态只能是 0（正常）或 1（停用）', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (314, 'valid', 'valid.member.status.required', '会员状态不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (315, 'valid', 'valid.menu.component.max', '组件路径不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (316, 'valid', 'valid.menu.key.max', '菜单标识不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (317, 'valid', 'valid.menu.key.required', '菜单标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (318, 'valid', 'valid.menu.moduleCode.max', '模块编码不能超过 32 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (319, 'valid', 'valid.menu.name.max', '菜单名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (320, 'valid', 'valid.menu.name.required', '菜单名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);

INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (321, 'valid', 'valid.menu.path.max', '路由地址不能超过 255 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (322, 'valid', 'valid.menu.perms.max', '权限码不能超过 128 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (323, 'valid', 'valid.menu.type.pattern', '菜单类型只能是 M / C / F', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (324, 'valid', 'valid.menu.type.required', '菜单类型不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (325, 'valid', 'valid.nickname.max', '昵称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (326, 'valid', 'valid.nickname.required', '昵称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (327, 'valid', 'valid.notice.title.max', '公告标题不能超过 200 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (328, 'valid', 'valid.notice.title.required', '公告标题不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (329, 'valid', 'valid.online.sessions.required', '请选择要强退的会话', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (330, 'valid', 'valid.password.new.required', '新密码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (331, 'valid', 'valid.password.new.size', '新密码长度必须在 6~64 个字符之间', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (332, 'valid', 'valid.password.old.max', '原密码不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (333, 'valid', 'valid.password.old.required', '原密码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (334, 'valid', 'valid.password.policy.basic', '密码至少 8 位，且必须同时包含英文字母和数字', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (335, 'valid', 'valid.password.policy.strong', '密码至少 10 位，且必须同时包含大写字母、小写字母、数字和符号', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (336, 'valid', 'valid.password.size', '密码长度必须在 6~64 个字符之间', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (337, 'valid', 'valid.phone.max', '手机号不能超过 32 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (338, 'valid', 'valid.post.code.max', '岗位编码不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (339, 'valid', 'valid.post.code.required', '岗位编码不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (340, 'valid', 'valid.post.name.max', '岗位名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (341, 'valid', 'valid.post.name.required', '岗位名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (342, 'valid', 'valid.remark.max', '备注不能超过 500 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (343, 'valid', 'valid.role.key.max', '角色标识不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (344, 'valid', 'valid.role.key.required', '角色标识不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (345, 'valid', 'valid.role.name.max', '角色名称不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (346, 'valid', 'valid.role.name.required', '角色名称不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (347, 'valid', 'valid.user.username.max', '用户名不能超过 64 个字符', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);
INSERT INTO i18n_key (key_id, namespace, key_code, default_value, module_code, status, remark, create_time) VALUES (348, 'valid', 'valid.username.required', '用户名不能为空', 'system', '0', 'seed from messages*.properties', CURRENT_TIMESTAMP);

-- 译文（zh-CN / en-US）
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (1, 1, 0, 'zh-CN', '文章不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (2, 1, 0, 'en-US', 'Article not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (3, 2, 0, 'zh-CN', '轮播不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (4, 2, 0, 'en-US', 'Banner not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (5, 3, 0, 'zh-CN', '结束时间必须晚于开始时间', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (6, 3, 0, 'en-US', 'End time must be later than start time', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (7, 4, 0, 'zh-CN', '区块标识已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (8, 4, 0, 'en-US', 'Block key already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (9, 5, 0, 'zh-CN', '区块不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (10, 5, 0, 'en-US', 'Block not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (11, 6, 0, 'zh-CN', '区块类型只支持 html / image', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (12, 6, 0, 'en-US', 'Block type must be html or image', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (13, 7, 0, 'zh-CN', '栏目不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (14, 7, 0, 'en-US', 'Category not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (15, 8, 0, 'zh-CN', '{0}格式不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (16, 8, 0, 'en-US', '{0} has an invalid format', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (17, 9, 0, 'zh-CN', '字段标识已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (18, 9, 0, 'en-US', 'Field key already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (19, 10, 0, 'zh-CN', '模型字段不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (20, 10, 0, 'en-US', 'Model field not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (21, 11, 0, 'zh-CN', '单选 / 多选字段必须配置选项', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (22, 11, 0, 'en-US', 'Select and checkbox fields require options', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (23, 12, 0, 'zh-CN', '{0}不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (24, 12, 0, 'en-US', '{0} must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (25, 13, 0, 'zh-CN', '字段类型不支持', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (26, 13, 0, 'en-US', 'Unsupported field type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (27, 14, 0, 'zh-CN', '内置模型不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (28, 14, 0, 'en-US', 'Built-in models cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (29, 15, 0, 'zh-CN', '内容模型不存在或不属于当前站点', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (30, 15, 0, 'en-US', 'Content model not found or does not belong to this site', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (31, 16, 0, 'zh-CN', '模型标识已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (32, 16, 0, 'en-US', 'Model key already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (33, 17, 0, 'zh-CN', '内容模型不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (34, 17, 0, 'en-US', 'Content model not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (35, 18, 0, 'zh-CN', '模型已被栏目、单页或内容字段引用，无法删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (36, 18, 0, 'en-US', 'The model is referenced by categories, pages or content fields', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (37, 19, 0, 'zh-CN', '模型类型只支持 article / gallery / page', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (38, 19, 0, 'en-US', 'Model type must be article, gallery or page', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (39, 20, 0, 'zh-CN', '请先删除下级导航项', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (40, 20, 0, 'en-US', 'Delete child navigation items first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (41, 21, 0, 'zh-CN', '导航项不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (42, 21, 0, 'en-US', 'Navigation item not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (43, 22, 0, 'zh-CN', '导航标识已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (44, 22, 0, 'en-US', 'Navigation key already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (45, 23, 0, 'zh-CN', '导航不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (46, 23, 0, 'en-US', 'Navigation not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (47, 24, 0, 'zh-CN', '上级导航项不合法', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (48, 24, 0, 'en-US', 'Invalid navigation parent', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (49, 25, 0, 'zh-CN', '导航项目标不存在或不属于当前站点', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (50, 25, 0, 'en-US', 'Navigation target not found or does not belong to this site', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (51, 26, 0, 'zh-CN', '外链导航项必须填写地址', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (52, 26, 0, 'en-US', 'External navigation items require a URL', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (53, 27, 0, 'zh-CN', '单页标识已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (54, 27, 0, 'en-US', 'Page key already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (55, 28, 0, 'zh-CN', '单页不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (56, 28, 0, 'en-US', 'Page not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (57, 29, 0, 'zh-CN', '单页已被导航项引用，请先移除引用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (58, 29, 0, 'en-US', 'The page is referenced by navigation items; remove those references first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (59, 30, 0, 'zh-CN', '预览目标类型不支持', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (60, 30, 0, 'en-US', 'Unsupported preview target', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (61, 31, 0, 'zh-CN', '预览模板与目标类型不匹配', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (62, 31, 0, 'en-US', 'Preview template does not match the target type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (63, 32, 0, 'zh-CN', '预览票据无效、已过期或已使用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (64, 32, 0, 'en-US', 'Preview ticket is invalid, expired or already used', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (65, 33, 0, 'zh-CN', '站点下还有轮播，不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (66, 33, 0, 'en-US', 'Site still has banners and cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (67, 34, 0, 'zh-CN', '站点下还有区块，不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (68, 34, 0, 'en-US', 'Site still has blocks and cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (69, 35, 0, 'zh-CN', '站点下还有自定义模型，不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (70, 35, 0, 'en-US', 'Site still has custom models and cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (71, 36, 0, 'zh-CN', '站点下还有导航，不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (72, 36, 0, 'en-US', 'Site still has navigations and cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (73, 37, 0, 'zh-CN', '站点下还有单页，不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (74, 37, 0, 'en-US', 'Site still has pages and cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (75, 38, 0, 'zh-CN', '；', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (76, 38, 0, 'en-US', '; ', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (77, 39, 0, 'zh-CN', '操作成功', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (78, 39, 0, 'en-US', 'Success', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (79, 40, 0, 'zh-CN', '操作失败', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (80, 40, 0, 'en-US', 'Operation failed', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (81, 41, 0, 'zh-CN', '请求参数不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (82, 41, 0, 'en-US', 'Invalid request parameters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (83, 42, 0, 'zh-CN', '请先阅读并同意用户协议', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (84, 42, 0, 'en-US', 'Please read and accept the user agreement first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (85, 43, 0, 'zh-CN', '开发消息通道未装配', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (86, 43, 0, 'en-US', 'The development message channel is not wired', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (87, 44, 0, 'zh-CN', '通道已停用，请先启用再测试发送', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (88, 44, 0, 'en-US', 'The channel is disabled. Enable it before sending a test', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (89, 45, 0, 'zh-CN', '生产通道尚未实现，请先部署 MemberSmsSender / MemberEmailSender', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (90, 45, 0, 'en-US', 'The production channel is not implemented yet. Deploy MemberSmsSender / MemberEmailSender first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (91, 46, 0, 'zh-CN', '验证码发送失败，请稍后重试或联系管理员', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (92, 46, 0, 'en-US', 'Failed to send the verification code. Try again later or contact the administrator', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (93, 47, 0, 'zh-CN', '换绑验证码已过期，请重新获取', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (94, 47, 0, 'en-US', 'The contact change verification code has expired. Request a new one', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (95, 48, 0, 'zh-CN', '换绑验证码不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (96, 48, 0, 'en-US', 'The contact change verification code is incorrect', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (97, 49, 0, 'zh-CN', '验证码与当前填写的新联系方式不一致，请重新获取', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (98, 49, 0, 'en-US', 'The code was sent to a different contact. Request a new code for this value', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (99, 50, 0, 'zh-CN', '新联系方式与当前一致，请更换后再试', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (100, 50, 0, 'en-US', 'The new contact is the same as the current one. Use a different value', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (101, 51, 0, 'zh-CN', '该邮箱已被使用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (102, 51, 0, 'en-US', 'This email address is already in use', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (103, 52, 0, 'zh-CN', '注册必须填写邮箱', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (104, 52, 0, 'en-US', 'Email address is required for registration', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (105, 53, 0, 'zh-CN', '不能把账号合并到自身', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (106, 53, 0, 'en-US', 'A member cannot be merged into itself', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (107, 54, 0, 'zh-CN', '目标会员不存在或已停用，请先启用目标账号', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (108, 54, 0, 'en-US', 'The target member does not exist or is disabled. Enable the target account first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (109, 55, 0, 'zh-CN', '该手机号已被使用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (110, 55, 0, 'en-US', 'This mobile number is already in use', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (111, 56, 0, 'zh-CN', '注册必须填写手机号', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (112, 56, 0, 'en-US', 'Mobile number is required for registration', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (113, 57, 0, 'zh-CN', '当前会员已绑定该平台，请先在个人中心解绑', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (114, 57, 0, 'en-US', 'This provider is already linked to your account. Unlink it from your profile first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (115, 58, 0, 'zh-CN', '该第三方账号已绑定其他会员，请更换账号或先解绑', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (116, 58, 0, 'en-US', 'This social account is already linked to another member. Use a different account or unlink it first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (117, 59, 0, 'zh-CN', '当前登录会员与待绑定账号不一致，请登录原账号后再绑定', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (118, 59, 0, 'en-US', 'The signed-in member does not match the account to bind. Sign in with the original account first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (119, 60, 0, 'zh-CN', '绑定凭证无效或已过期，请重新发起第三方登录', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (120, 60, 0, 'en-US', 'The binding ticket is invalid or expired. Start social login again', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (121, 61, 0, 'zh-CN', '授权码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (122, 61, 0, 'en-US', 'Authorization code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (123, 62, 0, 'zh-CN', '扩展参数必须是合法的 JSON', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (124, 62, 0, 'en-US', 'Extra parameters must be valid JSON', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (125, 63, 0, 'zh-CN', '当前账号尚未设置密码，解绑后可能无法登录；请先设置密码', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (126, 63, 0, 'en-US', 'This account has no password. Set a password before unlinking the last social login method', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (127, 64, 0, 'zh-CN', '该平台不支持小程序登录接口，请从门户发起授权', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (128, 64, 0, 'en-US', 'This provider does not support the mini program login API. Start authorization from the portal', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (129, 65, 0, 'zh-CN', '该第三方账号尚未绑定会员，请先用账号密码登录后在个人中心绑定', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (130, 65, 0, 'en-US', 'This social account is not linked to a member yet. Sign in with your password and link it from your profile first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (131, 66, 0, 'zh-CN', '该第三方登录平台尚未配置完成，请联系管理员', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (132, 66, 0, 'en-US', 'This social login provider is not fully configured. Contact the administrator', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (133, 67, 0, 'zh-CN', '登录凭证无效或已过期，请重新发起第三方登录', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (134, 67, 0, 'en-US', 'The login ticket is invalid or expired. Start social login again', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (135, 68, 0, 'zh-CN', '账号已设置密码，请使用修改密码', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (136, 68, 0, 'en-US', 'A password is already set. Use the change password form', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (137, 69, 0, 'zh-CN', '该账号尚未设置密码，请先使用第三方登录后在个人中心设置', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (138, 69, 0, 'en-US', 'This account has no password yet. Sign in with social login and set one in your profile', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (139, 70, 0, 'zh-CN', '验证码已过期，请重新获取', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (140, 70, 0, 'en-US', 'Verification code has expired. Please request a new one', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (141, 71, 0, 'zh-CN', '验证码不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (142, 71, 0, 'en-US', 'Verification code is incorrect', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (143, 72, 0, 'zh-CN', '性别取值不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (144, 72, 0, 'en-US', 'Invalid gender value', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (145, 73, 0, 'zh-CN', '会员状态只能是启用或停用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (146, 73, 0, 'en-US', 'Member status must be enabled or disabled', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (147, 74, 0, 'zh-CN', '该用户名已被使用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (148, 74, 0, 'en-US', 'This username is already in use', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (149, 75, 0, 'zh-CN', '用户名不能包含 @，也不能全部为数字', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (150, 75, 0, 'en-US', 'The username must not contain @ or consist only of digits', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (151, 76, 0, 'zh-CN', '昵称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (152, 76, 0, 'en-US', 'Nickname must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (153, 77, 0, 'zh-CN', '新密码不能与原密码相同', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (154, 77, 0, 'en-US', 'The new password must differ from the current one', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (155, 78, 0, 'zh-CN', '未登录或登录已过期', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (156, 78, 0, 'en-US', 'Not signed in or session expired', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (157, 79, 0, 'zh-CN', '没有权限执行该操作', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (158, 79, 0, 'en-US', 'You do not have permission to perform this action', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (159, 80, 0, 'zh-CN', '评论功能已关闭，请先在会员设置中开启', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (160, 80, 0, 'en-US', 'Comments are disabled. Enable them in member settings first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (161, 81, 0, 'zh-CN', '会员功能已关闭，请先在系统参数中开启', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (162, 81, 0, 'en-US', 'Member features are disabled. Enable them in system settings first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (163, 82, 0, 'zh-CN', '第三方登录已关闭，请先在会员设置中开启', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (164, 82, 0, 'en-US', 'Social login is disabled. Enable it in member settings first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (165, 83, 0, 'zh-CN', '第三方登录平台「{0}」已停用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (166, 83, 0, 'en-US', 'Social login provider "{0}" is disabled', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (167, 84, 0, 'zh-CN', '资源不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (168, 84, 0, 'en-US', 'Resource not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (169, 85, 0, 'zh-CN', '会员不存在或已被删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (170, 85, 0, 'en-US', 'Member not found or already deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (171, 86, 0, 'zh-CN', '消息通道配置不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (172, 86, 0, 'en-US', 'Channel configuration not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (173, 87, 0, 'zh-CN', '评论不存在或已被删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (174, 87, 0, 'en-US', 'Comment not found or already deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (175, 88, 0, 'zh-CN', '第三方账号绑定不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (176, 88, 0, 'en-US', 'Social account binding not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (177, 89, 0, 'zh-CN', '第三方登录平台不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (178, 89, 0, 'en-US', 'Social login provider not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (179, 90, 0, 'zh-CN', '请求方法不支持', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (180, 90, 0, 'en-US', 'Request method not supported', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (181, 91, 0, 'zh-CN', '不支持的请求方法：{0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (182, 91, 0, 'en-US', 'Request method not supported: {0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (183, 92, 0, 'zh-CN', '请求过于频繁，请稍后再试', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (184, 92, 0, 'en-US', 'Too many requests, please try again later', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (185, 93, 0, 'zh-CN', '操作过于频繁，请 {0} 分钟后再试', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (186, 93, 0, 'en-US', 'Too many requests. Please try again in {0} minute(s)', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (187, 94, 0, 'zh-CN', '用户名或密码错误', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (188, 94, 0, 'en-US', 'Incorrect username or password', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (189, 95, 0, 'zh-CN', '账号已被停用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (190, 95, 0, 'en-US', 'This account has been disabled', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (191, 96, 0, 'zh-CN', '验证码错误或已过期', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (192, 96, 0, 'en-US', 'Captcha is incorrect or has expired', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (193, 97, 0, 'zh-CN', '验证码错误次数过多，请重新获取', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (194, 97, 0, 'en-US', 'Too many incorrect captcha attempts. Please request a new captcha', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (195, 98, 0, 'zh-CN', '账号已被锁定，请稍后再试', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (196, 98, 0, 'en-US', 'This account is locked, please try again later', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (197, 99, 0, 'zh-CN', '密码错误次数过多，账号已锁定 {0} 分钟', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (198, 99, 0, 'en-US', 'Too many failed attempts. The account is locked for {0} minute(s)', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (199, 100, 0, 'zh-CN', '账号已锁定，请 {0} 分钟后再试', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (200, 100, 0, 'en-US', 'Account is locked. Please try again in {0} minute(s)', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (201, 101, 0, 'zh-CN', '原密码不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (202, 101, 0, 'en-US', 'Current password is incorrect', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (203, 102, 0, 'zh-CN', '账号尚未设置登录密码', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (204, 102, 0, 'en-US', 'This account has not set a login password', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (205, 103, 0, 'zh-CN', '该账号通过第三方登录创建，尚未设置登录密码。请使用已绑定的第三方账号登录，并在个人中心设置密码', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (206, 103, 0, 'en-US', 'This account was created through social login and has no password yet. Sign in with a linked social account and set a password in your profile', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (207, 104, 0, 'zh-CN', '文件上传失败', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (208, 104, 0, 'en-US', 'File upload failed', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (209, 105, 0, 'zh-CN', '文件类型不允许', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (210, 105, 0, 'en-US', 'File type is not allowed', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (211, 106, 0, 'zh-CN', '文件超过大小限制', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (212, 106, 0, 'en-US', 'File exceeds the size limit', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (213, 107, 0, 'zh-CN', '文件不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (214, 107, 0, 'en-US', 'File not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (215, 108, 0, 'zh-CN', '系统内部错误', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (216, 108, 0, 'en-US', 'Internal server error', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (217, 109, 0, 'zh-CN', '导入文件为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (218, 109, 0, 'en-US', 'The import file is empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (219, 110, 0, 'zh-CN', 'CSV 格式错误：{0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (220, 110, 0, 'en-US', 'CSV format error: {0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (221, 111, 0, 'zh-CN', '未知语言：{0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (222, 111, 0, 'en-US', 'Unknown language: {0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (223, 112, 0, 'zh-CN', '第 {0} 行占位符不一致', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (224, 112, 0, 'en-US', 'Placeholder mismatch on line {0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (225, 113, 0, 'zh-CN', '翻译键已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (226, 113, 0, 'en-US', 'Translation key already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (227, 114, 0, 'zh-CN', '该翻译键已有译文，请停用而不是删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (228, 114, 0, 'en-US', 'This key already has translations. Disable it instead of deleting it', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (229, 115, 0, 'zh-CN', '翻译键不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (230, 115, 0, 'en-US', 'Translation key not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (231, 116, 0, 'zh-CN', '语言编码已存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (232, 116, 0, 'en-US', 'Language code already exists', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (233, 117, 0, 'zh-CN', '语言编码不合法，请使用 BCP 47 格式，例如 zh-CN', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (234, 117, 0, 'en-US', 'Invalid language code. Use BCP 47, for example zh-CN', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (235, 118, 0, 'zh-CN', '默认语言不能停用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (236, 118, 0, 'en-US', 'The default language cannot be disabled', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (237, 119, 0, 'zh-CN', '该语言已有译文或语言包，不能删除', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (238, 119, 0, 'en-US', 'This language already has translations or packs and cannot be deleted', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (239, 120, 0, 'zh-CN', '语言不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (240, 120, 0, 'en-US', 'Language not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (241, 121, 0, 'zh-CN', '没有可发布的译文', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (242, 121, 0, 'en-US', 'No translation is available to publish', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (243, 122, 0, 'zh-CN', '语言包版本不存在', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (244, 122, 0, 'en-US', 'Language pack version not found', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (245, 123, 0, 'zh-CN', '语言包快照损坏，无法回滚', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (246, 123, 0, 'en-US', 'Language pack snapshot is damaged and cannot be rolled back', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (247, 124, 0, 'zh-CN', '目标语言未启用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (248, 124, 0, 'en-US', 'Target language is disabled', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (249, 125, 0, 'zh-CN', '占位符与默认文案不一致', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (250, 125, 0, 'en-US', 'Placeholders do not match the default text', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (251, 126, 0, 'zh-CN', '{0} 天', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (252, 126, 0, 'en-US', '{0} d', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (253, 127, 0, 'zh-CN', '{0} 小时', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (254, 127, 0, 'en-US', '{0} h', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (255, 128, 0, 'zh-CN', '{0} 分', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (256, 128, 0, 'en-US', '{0} min', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (257, 129, 0, 'zh-CN', '0 秒', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (258, 129, 0, 'en-US', '0 s', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (259, 130, 0, 'zh-CN', '当前未启用 Redis：验证码与会话保存在本机内存，以下为 Caffeine 统计。多实例部署请把 lx.redis.enabled 改为 true。', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (260, 130, 0, 'en-US', 'Redis is not enabled: captchas and sessions live in this machine''s memory and the figures below are Caffeine statistics. Set lx.redis.enabled to true for multi-instance deployments.', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (261, 131, 0, 'zh-CN', '已启用 Redis：以下为 INFO 摘要与验证码 Key 统计。', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (262, 131, 0, 'en-US', 'Redis is enabled: the INFO summary and captcha key statistics are shown below.', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (263, 132, 0, 'zh-CN', '已启用 Redis，但本次读取失败，已降级展示验证码存储统计。', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (264, 132, 0, 'en-US', 'Redis is enabled but this read failed, so the captcha cache statistics are shown instead.', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (265, 133, 0, 'zh-CN', '已启用 Redis，但容器里没有 StringRedisTemplate，已降级展示验证码存储统计。', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (266, 133, 0, 'en-US', 'Redis is enabled but no StringRedisTemplate is available in the container, so the captcha cache statistics are shown instead.', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (267, 134, 0, 'zh-CN', '未找到 StringRedisTemplate，请检查 spring-boot-starter-data-redis 依赖', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (268, 134, 0, 'en-US', 'No StringRedisTemplate found; check the spring-boot-starter-data-redis dependency', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (269, 135, 0, 'zh-CN', 'Redis 读取失败: {0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (270, 135, 0, 'en-US', 'Failed to read Redis: {0}', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (271, 136, 0, 'zh-CN', '头像地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (272, 136, 0, 'en-US', 'Avatar URL must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (273, 137, 0, 'zh-CN', '作者署名不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (274, 137, 0, 'en-US', 'Author name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (275, 138, 0, 'zh-CN', '请选择定时发布时间', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (276, 138, 0, 'en-US', 'Select a schedule time', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (277, 139, 0, 'zh-CN', '来源不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (278, 139, 0, 'en-US', 'Source must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (279, 140, 0, 'zh-CN', '摘要不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (280, 140, 0, 'en-US', 'Summary must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (281, 141, 0, 'zh-CN', '文章标题不能超过 200 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (282, 141, 0, 'en-US', 'Article title must not exceed 200 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (283, 142, 0, 'zh-CN', '文章标题不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (284, 142, 0, 'en-US', 'Article title must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (285, 143, 0, 'zh-CN', '轮播分组不能超过 32 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (286, 143, 0, 'en-US', 'Banner group must not exceed 32 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (287, 144, 0, 'zh-CN', '轮播分组不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (288, 144, 0, 'en-US', 'Banner group must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (289, 145, 0, 'zh-CN', '轮播图片地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (290, 145, 0, 'en-US', 'Banner image must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (291, 146, 0, 'zh-CN', '跳转地址不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (292, 146, 0, 'en-US', 'Banner link must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (293, 147, 0, 'zh-CN', '轮播标题不能超过 200 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (294, 147, 0, 'en-US', 'Banner title must not exceed 200 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (295, 148, 0, 'zh-CN', '区块标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (296, 148, 0, 'en-US', 'Block key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (297, 149, 0, 'zh-CN', '区块标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (298, 149, 0, 'en-US', 'Block key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (299, 150, 0, 'zh-CN', '区块名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (300, 150, 0, 'en-US', 'Block name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (301, 151, 0, 'zh-CN', '区块名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (302, 151, 0, 'en-US', 'Block name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (303, 152, 0, 'zh-CN', '请选择区块类型', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (304, 152, 0, 'en-US', 'Select a block type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (305, 153, 0, 'zh-CN', '栏目标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (306, 153, 0, 'en-US', 'Category key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (307, 154, 0, 'zh-CN', '栏目标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (308, 154, 0, 'en-US', 'Category key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (309, 155, 0, 'zh-CN', '栏目名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (310, 155, 0, 'en-US', 'Category name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (311, 156, 0, 'zh-CN', '栏目名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (312, 156, 0, 'en-US', 'Category name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (313, 157, 0, 'zh-CN', '请选择栏目', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (314, 157, 0, 'en-US', 'Select a category', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (315, 158, 0, 'zh-CN', '栏目模板不在白名单内', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (316, 158, 0, 'en-US', 'Category template is not in the allowed list', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (317, 159, 0, 'zh-CN', '封面地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (318, 159, 0, 'en-US', 'Cover must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (319, 160, 0, 'zh-CN', '默认值不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (320, 160, 0, 'en-US', 'Default value must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (321, 161, 0, 'zh-CN', '字段标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (322, 161, 0, 'en-US', 'Field key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (323, 162, 0, 'zh-CN', '字段标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (324, 162, 0, 'en-US', 'Field key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (325, 163, 0, 'zh-CN', '字段名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (326, 163, 0, 'en-US', 'Field name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (327, 164, 0, 'zh-CN', '字段名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (328, 164, 0, 'en-US', 'Field name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (329, 165, 0, 'zh-CN', '选项配置不能超过 4000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (330, 165, 0, 'en-US', 'Options must not exceed 4000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (331, 166, 0, 'zh-CN', '请选择字段类型', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (332, 166, 0, 'en-US', 'Select a field type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (333, 167, 0, 'zh-CN', '校验配置不能超过 1000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (334, 167, 0, 'en-US', 'Validation rules must not exceed 1000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (335, 168, 0, 'zh-CN', '图标标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (336, 168, 0, 'en-US', 'Icon must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (337, 169, 0, 'zh-CN', 'Logo 地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (338, 169, 0, 'en-US', 'Logo must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (339, 170, 0, 'zh-CN', '模型标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (340, 170, 0, 'en-US', 'Model key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (341, 171, 0, 'zh-CN', '模型标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (342, 171, 0, 'en-US', 'Model key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (343, 172, 0, 'zh-CN', '模型名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (344, 172, 0, 'en-US', 'Model name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (345, 173, 0, 'zh-CN', '模型名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (346, 173, 0, 'en-US', 'Model name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (347, 174, 0, 'zh-CN', '请选择内容模型', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (348, 174, 0, 'en-US', 'Select a content model', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (349, 175, 0, 'zh-CN', '请选择模型类型', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (350, 175, 0, 'en-US', 'Select a model type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (351, 176, 0, 'zh-CN', '导航项名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (352, 176, 0, 'en-US', 'Navigation item name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (353, 177, 0, 'zh-CN', '导航项名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (354, 177, 0, 'en-US', 'Navigation item name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (355, 178, 0, 'zh-CN', '请选择导航项目标类型', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (356, 178, 0, 'en-US', 'Select a navigation item target type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (357, 179, 0, 'zh-CN', '导航项地址不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (358, 179, 0, 'en-US', 'Navigation item URL must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (359, 180, 0, 'zh-CN', '导航标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (360, 180, 0, 'en-US', 'Navigation key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (361, 181, 0, 'zh-CN', '导航标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (362, 181, 0, 'en-US', 'Navigation key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (363, 182, 0, 'zh-CN', '导航名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (364, 182, 0, 'en-US', 'Navigation name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (365, 183, 0, 'zh-CN', '导航名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (366, 183, 0, 'en-US', 'Navigation name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (367, 184, 0, 'zh-CN', '请选择导航位置', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (368, 184, 0, 'en-US', 'Select a navigation position', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (369, 185, 0, 'zh-CN', '请选择导航', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (370, 185, 0, 'en-US', 'Select a navigation', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (371, 186, 0, 'zh-CN', '单页标识不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (372, 186, 0, 'en-US', 'Page key must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (373, 187, 0, 'zh-CN', '单页标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (374, 187, 0, 'en-US', 'Page key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (375, 188, 0, 'zh-CN', '单页名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (376, 188, 0, 'en-US', 'Page name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (377, 189, 0, 'zh-CN', '单页名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (378, 189, 0, 'en-US', 'Page name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (379, 190, 0, 'zh-CN', '单页模板不在白名单内', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (380, 190, 0, 'en-US', 'Page template is not in the allowed list', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (381, 191, 0, 'zh-CN', '栏目路径不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (382, 191, 0, 'en-US', 'Category path must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (383, 192, 0, 'zh-CN', 'SEO 描述不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (384, 192, 0, 'en-US', 'SEO description must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (385, 193, 0, 'zh-CN', 'SEO 关键词不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (386, 193, 0, 'en-US', 'SEO keywords must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (387, 194, 0, 'zh-CN', 'SEO 标题不能超过 200 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (388, 194, 0, 'en-US', 'SEO title must not exceed 200 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (389, 195, 0, 'zh-CN', '绑定域名不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (390, 195, 0, 'en-US', 'Domain must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (391, 196, 0, 'zh-CN', '站点标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (392, 196, 0, 'en-US', 'Site key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (393, 197, 0, 'zh-CN', '站点标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (394, 197, 0, 'en-US', 'Site key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (395, 198, 0, 'zh-CN', '站点名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (396, 198, 0, 'en-US', 'Site name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (397, 199, 0, 'zh-CN', '站点名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (398, 199, 0, 'en-US', 'Site name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (399, 200, 0, 'zh-CN', '请选择站点', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (400, 200, 0, 'en-US', 'Select a site', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (401, 201, 0, 'zh-CN', '门户主题不在白名单内', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (402, 201, 0, 'en-US', 'Theme is not in the allowed list', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (403, 202, 0, 'zh-CN', '门户主题编码不能超过 32 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (404, 202, 0, 'en-US', 'Theme code must not exceed 32 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (405, 203, 0, 'zh-CN', 'URL 片段不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (406, 203, 0, 'en-US', 'URL slug must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (407, 204, 0, 'zh-CN', '来源地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (408, 204, 0, 'en-US', 'Source URL must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (409, 205, 0, 'zh-CN', '标签标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (410, 205, 0, 'en-US', 'Tag key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (411, 206, 0, 'zh-CN', '标签标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (412, 206, 0, 'en-US', 'Tag key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (413, 207, 0, 'zh-CN', '标签名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (414, 207, 0, 'en-US', 'Tag name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (415, 208, 0, 'zh-CN', '标签名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (416, 208, 0, 'en-US', 'Tag name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (417, 209, 0, 'zh-CN', '模板标识不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (418, 209, 0, 'en-US', 'Template must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (419, 210, 0, 'zh-CN', '评论内容不能超过 1000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (420, 210, 0, 'en-US', 'Comment must not exceed 1000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (421, 211, 0, 'zh-CN', '评论内容不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (422, 211, 0, 'en-US', 'Comment must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (423, 212, 0, 'zh-CN', '参数 ID 不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (424, 212, 0, 'en-US', 'Setting ID must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (425, 213, 0, 'zh-CN', '至少提交一个参数', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (426, 213, 0, 'en-US', 'Submit at least one setting', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (427, 214, 0, 'zh-CN', '参数键名不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (428, 214, 0, 'en-US', 'Setting key must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (429, 215, 0, 'zh-CN', '参数键名不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (430, 215, 0, 'en-US', 'Setting key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (431, 216, 0, 'zh-CN', '参数名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (432, 216, 0, 'en-US', 'Setting name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (433, 217, 0, 'zh-CN', '参数名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (434, 217, 0, 'en-US', 'Setting name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (435, 218, 0, 'zh-CN', '控件选项不能超过 1000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (436, 218, 0, 'en-US', 'Options must not exceed 1000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (437, 219, 0, 'zh-CN', '控件类型不能超过 20 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (438, 219, 0, 'en-US', 'Control type must not exceed 20 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (439, 220, 0, 'zh-CN', '参数键值不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (440, 220, 0, 'en-US', 'Setting value must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (441, 221, 0, 'zh-CN', '参数键值不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (442, 221, 0, 'en-US', 'Setting value must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (443, 222, 0, 'zh-CN', '部门名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (444, 222, 0, 'en-US', 'Department name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (445, 223, 0, 'zh-CN', '部门名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (446, 223, 0, 'en-US', 'Department name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (447, 224, 0, 'zh-CN', '字典标签不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (448, 224, 0, 'en-US', 'Dictionary label must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (449, 225, 0, 'zh-CN', '字典标签不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (450, 225, 0, 'en-US', 'Dictionary label must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (451, 226, 0, 'zh-CN', '字典类型不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (452, 226, 0, 'en-US', 'Dictionary type must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (453, 227, 0, 'zh-CN', '字典类型不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (454, 227, 0, 'en-US', 'Dictionary type must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (455, 228, 0, 'zh-CN', '字典键值不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (456, 228, 0, 'en-US', 'Dictionary value must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (457, 229, 0, 'zh-CN', '字典键值不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (458, 229, 0, 'en-US', 'Dictionary value must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (459, 230, 0, 'zh-CN', '字典名称不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (460, 230, 0, 'en-US', 'Dictionary name must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (461, 231, 0, 'zh-CN', '字典名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (462, 231, 0, 'en-US', 'Dictionary name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (463, 232, 0, 'zh-CN', '字典类型编码不能超过 100 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (464, 232, 0, 'en-US', 'Dictionary type must not exceed 100 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (465, 233, 0, 'zh-CN', '字典类型编码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (466, 233, 0, 'en-US', 'Dictionary type must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (467, 234, 0, 'zh-CN', '邮箱格式不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (468, 234, 0, 'en-US', 'Email format is invalid', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (469, 235, 0, 'zh-CN', '邮箱不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (470, 235, 0, 'en-US', 'Email must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (471, 236, 0, 'zh-CN', '名称长度不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (472, 236, 0, 'en-US', 'File name must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (473, 237, 0, 'zh-CN', '文件名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (474, 237, 0, 'en-US', 'File name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (475, 238, 0, 'zh-CN', '一次最多导入 50 张表', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (476, 238, 0, 'en-US', 'At most 50 tables can be imported at once', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (477, 239, 0, 'zh-CN', '请至少选择一张表', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (478, 239, 0, 'en-US', 'Select at least one table', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (479, 240, 0, 'zh-CN', '翻译键不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (480, 240, 0, 'en-US', 'Translation key must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (481, 241, 0, 'zh-CN', '翻译键不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (482, 241, 0, 'en-US', 'Translation key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (483, 242, 0, 'zh-CN', '默认文案不能超过 2000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (484, 242, 0, 'en-US', 'Default text must not exceed 2000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (485, 243, 0, 'zh-CN', '命名空间不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (486, 243, 0, 'en-US', 'Namespace must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (487, 244, 0, 'zh-CN', '语言编码不能超过 16 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (488, 244, 0, 'en-US', 'Language code must not exceed 16 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (489, 245, 0, 'zh-CN', '语言编码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (490, 245, 0, 'en-US', 'Language code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (491, 246, 0, 'zh-CN', '语言名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (492, 246, 0, 'en-US', 'Language name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (493, 247, 0, 'zh-CN', '语言名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (494, 247, 0, 'en-US', 'Language name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (495, 248, 0, 'zh-CN', '译文不能超过 2000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (496, 248, 0, 'en-US', 'Translation must not exceed 2000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (497, 249, 0, 'zh-CN', 'Cron 表达式不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (498, 249, 0, 'en-US', 'Cron expression must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (499, 250, 0, 'zh-CN', 'Cron 表达式不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (500, 250, 0, 'en-US', 'Cron expression must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (501, 251, 0, 'zh-CN', '任务分组不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (502, 251, 0, 'en-US', 'Job group must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (503, 252, 0, 'zh-CN', '执行器不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (504, 252, 0, 'en-US', 'Invoke target must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (505, 253, 0, 'zh-CN', '执行器不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (506, 253, 0, 'en-US', 'Invoke target must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (507, 254, 0, 'zh-CN', '任务名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (508, 254, 0, 'en-US', 'Job name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (509, 255, 0, 'zh-CN', '任务名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (510, 255, 0, 'en-US', 'Job name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (511, 256, 0, 'zh-CN', '验证码长度不能超过 8 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (512, 256, 0, 'en-US', 'Captcha code must not exceed 8 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (513, 257, 0, 'zh-CN', '验证码标识长度不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (514, 257, 0, 'en-US', 'Captcha key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (515, 258, 0, 'zh-CN', '密码长度不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (516, 258, 0, 'en-US', 'Password must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (517, 259, 0, 'zh-CN', '密码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (518, 259, 0, 'en-US', 'Password must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (519, 260, 0, 'zh-CN', '用户名长度不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (520, 260, 0, 'en-US', 'Username must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (521, 261, 0, 'zh-CN', '账号不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (522, 261, 0, 'en-US', 'Account must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (523, 262, 0, 'zh-CN', '账号不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (524, 262, 0, 'en-US', 'Account must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (525, 263, 0, 'zh-CN', '验证码场景只能是 login / register / reset', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (526, 263, 0, 'en-US', 'Captcha scene must be one of login, register or reset', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (527, 264, 0, 'zh-CN', 'AccessKey 不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (528, 264, 0, 'en-US', 'AccessKey must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (529, 265, 0, 'zh-CN', 'AccessSecret 不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (530, 265, 0, 'en-US', 'AccessSecret must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (531, 266, 0, 'zh-CN', '邮箱格式不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (532, 266, 0, 'en-US', 'Email format is invalid', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (533, 267, 0, 'zh-CN', '服务商地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (534, 267, 0, 'en-US', 'Endpoint must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (535, 268, 0, 'zh-CN', '手机号格式不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (536, 268, 0, 'en-US', 'Mobile number format is invalid', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (537, 269, 0, 'zh-CN', '通道模式只能是 dev 或 prod', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (538, 269, 0, 'en-US', 'Channel mode must be dev or prod', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (539, 270, 0, 'zh-CN', '通道模式不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (540, 270, 0, 'en-US', 'Channel mode must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (541, 271, 0, 'zh-CN', '服务商标识不能超过 32 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (542, 271, 0, 'en-US', 'Provider must not exceed 32 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (543, 272, 0, 'zh-CN', '备注不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (544, 272, 0, 'en-US', 'Remark must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (545, 273, 0, 'zh-CN', '发送方标识不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (546, 273, 0, 'en-US', 'Sender must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (547, 274, 0, 'zh-CN', '短信签名不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (548, 274, 0, 'en-US', 'Sign name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (549, 275, 0, 'zh-CN', '通道状态只能是 0（启用）或 1（停用）', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (550, 275, 0, 'en-US', 'Channel status must be 0 (enabled) or 1 (disabled)', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (551, 276, 0, 'zh-CN', '通道状态不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (552, 276, 0, 'en-US', 'Channel status must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (553, 277, 0, 'zh-CN', '测试目标不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (554, 277, 0, 'en-US', 'Test target must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (555, 278, 0, 'zh-CN', '请填写测试接收的手机号或邮箱', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (556, 278, 0, 'en-US', 'Please enter the mobile number or email for the test', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (557, 279, 0, 'zh-CN', '模板编码不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (558, 279, 0, 'en-US', 'Template code must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (559, 280, 0, 'zh-CN', '不支持的通道类型', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (560, 280, 0, 'en-US', 'Unsupported channel type', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (561, 281, 0, 'zh-CN', '换绑验证码不能超过 16 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (562, 281, 0, 'en-US', 'The contact change verification code must not exceed 16 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (563, 282, 0, 'zh-CN', '换绑验证码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (564, 282, 0, 'en-US', 'The contact change verification code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (565, 283, 0, 'zh-CN', '邮箱格式不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (566, 283, 0, 'en-US', 'Email format is invalid', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (567, 284, 0, 'zh-CN', '手机号格式不正确', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (568, 284, 0, 'en-US', 'Mobile number format is invalid', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (569, 285, 0, 'zh-CN', '请先输入当前登录密码', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (570, 285, 0, 'en-US', 'Enter your current login password first', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (571, 286, 0, 'zh-CN', '联系方式类型只能是 mobile 或 email', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (572, 286, 0, 'en-US', 'Contact type must be mobile or email', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (573, 287, 0, 'zh-CN', '联系方式类型不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (574, 287, 0, 'en-US', 'Contact type must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (575, 288, 0, 'zh-CN', '新联系方式不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (576, 288, 0, 'en-US', 'The new contact must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (577, 289, 0, 'zh-CN', '请输入新的手机号或邮箱', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (578, 289, 0, 'en-US', 'Enter the new mobile number or email address', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (579, 290, 0, 'zh-CN', '会员等级不存在或已停用', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (580, 290, 0, 'en-US', 'Member level does not exist or is disabled', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (581, 291, 0, 'zh-CN', '请选择会员等级', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (582, 291, 0, 'en-US', 'Please select a member level', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (583, 292, 0, 'zh-CN', '请选择要停用的旧账号', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (584, 292, 0, 'en-US', 'Select the old account to disable', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (585, 293, 0, 'zh-CN', '请选择要保留的目标账号', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (586, 293, 0, 'en-US', 'Select the target account to keep', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (587, 294, 0, 'zh-CN', '授权端点不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (588, 294, 0, 'en-US', 'Authorize endpoint must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (589, 295, 0, 'zh-CN', 'ClientId 不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (590, 295, 0, 'en-US', 'ClientId must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (591, 296, 0, 'zh-CN', 'ClientSecret 不能超过 4000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (592, 296, 0, 'en-US', 'ClientSecret must not exceed 4000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (593, 297, 0, 'zh-CN', '授权码长度不能超过 512 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (594, 297, 0, 'en-US', 'Authorization code must not exceed 512 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (595, 298, 0, 'zh-CN', '授权码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (596, 298, 0, 'en-US', 'Authorization code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (597, 299, 0, 'zh-CN', '平台名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (598, 299, 0, 'en-US', 'Display name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (599, 300, 0, 'zh-CN', '扩展参数不能超过 2000 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (600, 300, 0, 'en-US', 'Extra parameters must not exceed 2000 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (601, 301, 0, 'zh-CN', '平台标识不能超过 32 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (602, 301, 0, 'en-US', 'Provider code must not exceed 32 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (603, 302, 0, 'zh-CN', '平台标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (604, 302, 0, 'en-US', 'Provider code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (605, 303, 0, 'zh-CN', '回调地址不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (606, 303, 0, 'en-US', 'Redirect URI must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (607, 304, 0, 'zh-CN', '备注不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (608, 304, 0, 'en-US', 'Remark must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (609, 305, 0, 'zh-CN', 'Scope 不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (610, 305, 0, 'en-US', 'Scope must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (611, 306, 0, 'zh-CN', '平台状态只能是 0（启用）或 1（停用）', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (612, 306, 0, 'en-US', 'Provider status must be 0 (enabled) or 1 (disabled)', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (613, 307, 0, 'zh-CN', '登录凭证长度不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (614, 307, 0, 'en-US', 'Login ticket must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (615, 308, 0, 'zh-CN', '登录凭证不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (616, 308, 0, 'en-US', 'Login ticket must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (617, 309, 0, 'zh-CN', 'Token 端点不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (618, 309, 0, 'en-US', 'Token endpoint must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (619, 310, 0, 'zh-CN', '用户信息端点不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (620, 310, 0, 'en-US', 'User info endpoint must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (621, 311, 0, 'zh-CN', '验证码不能超过 16 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (622, 311, 0, 'en-US', 'Verification code must not exceed 16 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (623, 312, 0, 'zh-CN', '验证码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (624, 312, 0, 'en-US', 'Verification code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (625, 313, 0, 'zh-CN', '会员状态只能是 0（正常）或 1（停用）', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (626, 313, 0, 'en-US', 'Member status must be 0 (normal) or 1 (disabled)', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (627, 314, 0, 'zh-CN', '会员状态不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (628, 314, 0, 'en-US', 'Member status must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (629, 315, 0, 'zh-CN', '组件路径不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (630, 315, 0, 'en-US', 'Component path must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (631, 316, 0, 'zh-CN', '菜单标识不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (632, 316, 0, 'en-US', 'Menu key must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (633, 317, 0, 'zh-CN', '菜单标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (634, 317, 0, 'en-US', 'Menu key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (635, 318, 0, 'zh-CN', '模块编码不能超过 32 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (636, 318, 0, 'en-US', 'Module code must not exceed 32 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (637, 319, 0, 'zh-CN', '菜单名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (638, 319, 0, 'en-US', 'Menu name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (639, 320, 0, 'zh-CN', '菜单名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (640, 320, 0, 'en-US', 'Menu name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (641, 321, 0, 'zh-CN', '路由地址不能超过 255 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (642, 321, 0, 'en-US', 'Route path must not exceed 255 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (643, 322, 0, 'zh-CN', '权限码不能超过 128 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (644, 322, 0, 'en-US', 'Permission code must not exceed 128 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (645, 323, 0, 'zh-CN', '菜单类型只能是 M / C / F', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (646, 323, 0, 'en-US', 'Menu type must be one of M, C or F', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (647, 324, 0, 'zh-CN', '菜单类型不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (648, 324, 0, 'en-US', 'Menu type must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (649, 325, 0, 'zh-CN', '昵称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (650, 325, 0, 'en-US', 'Nickname must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (651, 326, 0, 'zh-CN', '昵称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (652, 326, 0, 'en-US', 'Nickname must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (653, 327, 0, 'zh-CN', '公告标题不能超过 200 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (654, 327, 0, 'en-US', 'Notice title must not exceed 200 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (655, 328, 0, 'zh-CN', '公告标题不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (656, 328, 0, 'en-US', 'Notice title must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (657, 329, 0, 'zh-CN', '请选择要强退的会话', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (658, 329, 0, 'en-US', 'Select at least one session to force logout', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (659, 330, 0, 'zh-CN', '新密码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (660, 330, 0, 'en-US', 'New password must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (661, 331, 0, 'zh-CN', '新密码长度必须在 6~64 个字符之间', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (662, 331, 0, 'en-US', 'New password must be between 6 and 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (663, 332, 0, 'zh-CN', '原密码不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (664, 332, 0, 'en-US', 'Current password must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (665, 333, 0, 'zh-CN', '原密码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (666, 333, 0, 'en-US', 'Current password must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (667, 334, 0, 'zh-CN', '密码至少 8 位，且必须同时包含英文字母和数字', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (668, 334, 0, 'en-US', 'Password must be at least 8 characters and contain both letters and digits', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (669, 335, 0, 'zh-CN', '密码至少 10 位，且必须同时包含大写字母、小写字母、数字和符号', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (670, 335, 0, 'en-US', 'Password must be at least 10 characters and contain uppercase, lowercase, digits and symbols', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (671, 336, 0, 'zh-CN', '密码长度必须在 6~64 个字符之间', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (672, 336, 0, 'en-US', 'Password must be between 6 and 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (673, 337, 0, 'zh-CN', '手机号不能超过 32 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (674, 337, 0, 'en-US', 'Phone number must not exceed 32 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (675, 338, 0, 'zh-CN', '岗位编码不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (676, 338, 0, 'en-US', 'Post code must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (677, 339, 0, 'zh-CN', '岗位编码不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (678, 339, 0, 'en-US', 'Post code must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (679, 340, 0, 'zh-CN', '岗位名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (680, 340, 0, 'en-US', 'Post name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (681, 341, 0, 'zh-CN', '岗位名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (682, 341, 0, 'en-US', 'Post name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (683, 342, 0, 'zh-CN', '备注不能超过 500 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (684, 342, 0, 'en-US', 'Remark must not exceed 500 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (685, 343, 0, 'zh-CN', '角色标识不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (686, 343, 0, 'en-US', 'Role key must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (687, 344, 0, 'zh-CN', '角色标识不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (688, 344, 0, 'en-US', 'Role key must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (689, 345, 0, 'zh-CN', '角色名称不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (690, 345, 0, 'en-US', 'Role name must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (691, 346, 0, 'zh-CN', '角色名称不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (692, 346, 0, 'en-US', 'Role name must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (693, 347, 0, 'zh-CN', '用户名不能超过 64 个字符', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (694, 347, 0, 'en-US', 'Username must not exceed 64 characters', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (695, 348, 0, 'zh-CN', '用户名不能为空', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
INSERT INTO i18n_value (value_id, key_id, tenant_id, language_code, value_text, review_status, version, translated_by, translated_at, create_time) VALUES (696, 348, 0, 'en-US', 'Username must not be empty', '1', 1, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ===== V42 i18n / V42__i18n_value_published.sql =====
-- =====================================================================
-- 迁移 — 译文增加“最近发布值”（V42）
-- =====================================================================
-- 背景
--   i18n_value 是工作副本：后台保存草稿会改写 value_text 并把
--   review_status 置 0。若 MessageSource 只读 review_status=1，
--   草稿一保存，线上就会退回资源包（新键甚至直接消失），
--   与 docs/15 “保存草稿不影响线上”相矛盾。
--
-- 方案
--   value_text     工作副本，翻译工作台看到 / 编辑的就是它；
--   published_text 最近一次发布的值，MessageSource 与门户只读它；
--   review_status  0=有未发布修改 / 1=工作副本已发布。
--
--   V41 种子的 review_status 都是 1，回填 published_text 后
--   首次启动即可作为“已发布基线”继续对外服务。
-- =====================================================================

ALTER TABLE i18n_value ADD (published_text CLOB);
COMMENT ON COLUMN i18n_value.published_text IS '最近一次发布的译文；草稿修改不影响线上';

UPDATE i18n_value SET published_text = value_text WHERE review_status = '1';

-- ===== V43 member / V43__member_message.sql =====
-- =====================================================================
-- 迁移 — 会员站内消息（V43）
-- =====================================================================
-- 范围
--   1. mem_message            站内信：评论审核结果 + 后台手动发送的系统消息
--   2. mem.message.enabled    消息中心运行期开关（会员设置）
--   3. 消息管理菜单与按钮权限（menu_id 4060 段，module_code = 'member'）
--
-- 约定
--   - 只存 member_id + biz_type / biz_id，不建跨模块外键，不复制文章标题；
--     门户要展示“哪篇文章”时再用 CMS 公开接口补。
--   - 阅读状态 read_flag：0 未读 / 1 已读；重复标记已读幂等，不报错。
--   - 后台删除是逻辑删除（del_flag=1），保留发送记录，便于追溯。
--   - sys_config.config_id 非自增：V25 占 11~18、V26 占 19~25、V28 占 26、
--     V30 占 27、V31 占 28~30、V34 占 31~33，本脚本占用 34。
--   - 菜单与角色授权都写 NOT EXISTS，重复导入不产生重复行。
-- =====================================================================

CREATE TABLE mem_message (
  msg_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  member_id bigint NOT NULL,
  msg_type varchar(32) NOT NULL,
  title varchar(128) NOT NULL,
  content varchar(1000) NOT NULL,
  biz_type varchar(32) DEFAULT NULL,
  biz_id bigint DEFAULT NULL,
  read_flag char(1) NOT NULL DEFAULT '0',
  read_time TIMESTAMP(3) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (msg_id)
);
COMMENT ON TABLE mem_message IS '会员站内消息';
COMMENT ON COLUMN mem_message.msg_type IS 'comment_approved / comment_rejected / system';
COMMENT ON COLUMN mem_message.biz_type IS 'article / 其它业务类型';
COMMENT ON COLUMN mem_message.read_flag IS '0 未读 / 1 已读';

-- ---------------------------------------------------------------------
-- 1. 消息中心运行期开关（会员管理 → 会员设置）
-- ---------------------------------------------------------------------
INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 34, '消息中心开关', 'mem.message.enabled', 'true', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭后门户消息接口返回“消息中心已关闭”，评论审核也不再产生站内信；后台消息管理仍可查看历史' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 34);

-- ---------------------------------------------------------------------
-- 2. 会员管理 → 消息管理
-- ---------------------------------------------------------------------
-- 权限码
--   platform:member:message:list|send|remove
-- 消息开关只影响 /api/app/messages/**；后台发送 / 清理不受影响。

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4060, 'member:message', 4000, '消息管理', 'C', '/member/message', 'member/message/index', 'platform:member:message:list', 'bell', 5, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4060);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4061, 'member:message:send', 4060, '发送消息', 'F', NULL, NULL, 'platform:member:message:send', NULL, 1, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4061);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 4062, 'member:message:remove', 4060, '删除消息', 'F', NULL, NULL, 'platform:member:message:remove', NULL, 2, '0', '0', 'member', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 4062);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (4060, 4061, 4062) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );

CREATE INDEX idx_mem_message_member ON mem_message (tenant_id, member_id, read_flag, create_time);
CREATE INDEX idx_mem_message_time ON mem_message (tenant_id, member_id, create_time);

-- ===== V44 cms / V44__cms_content_i18n.sql =====
-- =====================================================================
-- 迁移 — CMS 内容多语言（V44）
-- =====================================================================
-- 范围
--   1. cms_content_i18n   文章 / 单页的各语言版本（人工填写，不接机翻）
--
-- 约定
--   - 默认语言仍存主表（cms_article / cms_page）；本表只存“其它语言”。
--   - 一个内容一个语言一行：唯一键 (owner_type, owner_id, lang)。
--   - status：0 草稿 / 1 已发布；门户只读已发布版本，未发布回退默认语言。
--   - 正文写入前由服务端 HtmlSanitizer 清洗，与主表同一套白名单。
--   - 不做级联删除：文章彻底删除时由业务层清理（与标签关联一致）。
-- =====================================================================

CREATE TABLE cms_content_i18n (
  i18n_id bigint NOT NULL,
  tenant_id bigint NOT NULL DEFAULT 0,
  owner_type varchar(16) NOT NULL,
  owner_id bigint NOT NULL,
  lang varchar(16) NOT NULL,
  title varchar(200) NOT NULL,
  summary varchar(500) DEFAULT NULL,
  content CLOB,
  seo_title varchar(200) DEFAULT NULL,
  seo_keywords varchar(255) DEFAULT NULL,
  seo_description varchar(500) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (i18n_id),
  CONSTRAINT uk_cms_i18n_owner_lang UNIQUE (owner_type, owner_id, lang)
);
COMMENT ON TABLE cms_content_i18n IS 'CMS 内容多语言版本';
COMMENT ON COLUMN cms_content_i18n.owner_type IS 'article / page';
COMMENT ON COLUMN cms_content_i18n.lang IS '语言代码，如 en-US';
COMMENT ON COLUMN cms_content_i18n.status IS '0 草稿 / 1 已发布';

CREATE INDEX idx_cms_i18n_lang ON cms_content_i18n (lang, status);

-- ===== V45 i18n / V45__i18n_portal_settings.sql =====
-- =====================================================================
-- 迁移 — 门户多语言设置（V45）
-- =====================================================================
-- 范围
--   门户语言寻址方式与默认语言（后台「多语言 → 门户设置」可改）
--
-- 参数（sys_config.config_id 非自增，按顺序占用）：
--   35 portal.i18n.mode              path / query / cookie
--   36 portal.i18n.defaultLang       语言代码，默认 zh-CN
--   37 portal.i18n.defaultLangInPath 默认语言是否也带前缀
--   38 portal.i18n.langs             门户对外语言，逗号分隔
--
-- 说明
--   - 这些参数只影响门户前端如何生成 / 识别语言 URL，不影响后台接口；
--   - 门户通过 /api/portal/i18n/config 读取（5 秒缓存），改完无需重启。
-- =====================================================================

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 35, '门户语言寻址方式', 'portal.i18n.mode', 'path', 'Y', 'select', 'path:query:cookie', CURRENT_TIMESTAMP, '0', 0, 'path=/en/article/1（推荐，SEO 最好）；query=/article/1?lang=en；cookie=URL 不变，只看 Cookie。切换会改变全站链接' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 35);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 36, '门户默认语言', 'portal.i18n.defaultLang', 'zh-CN', 'Y', 'select', 'zh-CN:en-US', CURRENT_TIMESTAMP, '0', 0, '默认语言不带 URL 前缀；做英文站时改成 en-US，此时 / 是英文、/zh-cn/ 是中文' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 36);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 37, '默认语言带前缀', 'portal.i18n.defaultLangInPath', 'false', 'Y', 'switch', 'true:false', CURRENT_TIMESTAMP, '0', 0, '关闭时默认语言在 /；打开后默认语言也带前缀（如 /zh-cn/），切换语言时所有地址都变，慎用' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 37);

INSERT INTO sys_config (config_id, config_name, config_key, config_value, config_type, control_type, config_options, create_time, del_flag, version, remark) SELECT 38, '门户对外语言', 'portal.i18n.langs', 'zh-CN,en-US', 'Y', 'text', NULL, CURRENT_TIMESTAMP, '0', 0, '门户允许切换的语言，逗号分隔；不在列表里的语言地址返回 404' WHERE NOT EXISTS (SELECT 1 FROM sys_config WHERE config_id = 38);

-- ===== V46 workflow / V46__workflow_schema.sql =====
-- =====================================================================
-- 迁移 — 工作流业务表（V46）
-- =====================================================================
-- 范围
--   1. wf_category     流程分类（后台列表分组）
--   2. wf_process_def  流程定义缓存（部署信息 + 启停状态）
--
-- 约定
--   - 引擎表 ACT_* 由 Flowable 自建（flowable.database-schema-update=true），
--     本迁移只管 wf_* 业务表，两边互不扫描。
--   - 一个流程 key 可能有多版本：wf_process_def 按 (process_key, version) 唯一，
--     同 key 最新版本由查询取 version 最大者，不额外加 is_latest 列。
--   - 审批意见不落本模块表：直接用 Flowable 的 ACT_HI_COMMENT。
--   - 第一刀不建 wf_business / wf_form* / wf_cc / wf_delegate，等业务接入再加。
--   - status：0 启用 / 1 停用；停用后不可新发起，已运行实例不受影响。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS（多库兼容约定，不用 INSERT IGNORE）。
-- =====================================================================

CREATE TABLE wf_category (
  category_id bigint NOT NULL,
  category_key varchar(64) NOT NULL,
  name varchar(64) NOT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  remark varchar(255) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (category_id),
  CONSTRAINT uk_wf_category_key UNIQUE (category_key)
);
COMMENT ON TABLE wf_category IS '工作流流程分类';
COMMENT ON COLUMN wf_category.status IS '0 启用 / 1 停用';

CREATE TABLE wf_process_def (
  def_id bigint NOT NULL,
  process_key varchar(128) NOT NULL,
  name varchar(128) NOT NULL,
  category_key varchar(64) DEFAULT NULL,
  version int NOT NULL DEFAULT 1,
  deployment_id varchar(64) NOT NULL,
  definition_id varchar(64) NOT NULL,
  resource_name varchar(255) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  remark varchar(255) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version_num int NOT NULL DEFAULT 0,
  PRIMARY KEY (def_id),
  CONSTRAINT uk_wf_def_key_version UNIQUE (process_key, version)
);
COMMENT ON TABLE wf_process_def IS '工作流流程定义缓存';
COMMENT ON COLUMN wf_process_def.status IS '0 启用 / 1 停用';

INSERT INTO wf_category (category_id, category_key, name, sort, status, remark, create_time, del_flag, version) SELECT 6100, 'common', '通用', 1, '0', '内置示例与通用审批', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM wf_category WHERE category_id = 6100);

CREATE INDEX idx_wf_def_key ON wf_process_def (process_key, status);

-- ===== V47 workflow / V47__workflow_menu.sql =====
-- =====================================================================
-- 迁移 — 工作流菜单与权限（V47）
-- =====================================================================
-- 约定
--   - 使用空闲的 6000 段，避开 system / file / cms / member / i18n。
--   - module_code='workflow'，模块关闭时 AuthService 按模块过滤，菜单不下发。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS（多库兼容约定，不用 INSERT IGNORE）。
--   - 只给超级管理员（role_id=1）授权；普通角色由管理员在角色页勾选。
--
-- 权限码
--   platform:workflow:process:list|import|status|remove
--   platform:workflow:task:todo|done|complete|reject
--   platform:workflow:instance:mine|start|withdraw
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6000, 'workflow', 0, '工作流', 'M', '/workflow', NULL, NULL, 'documentation', 7, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6000);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6010, 'workflow:process', 6000, '流程定义', 'C', '/workflow/process', 'workflow/process/index', 'platform:workflow:process:list', 'documentation', 1, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6010);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6011, 'workflow:process:import', 6010, '导入流程', 'F', NULL, NULL, 'platform:workflow:process:import', NULL, 1, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6011);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6012, 'workflow:process:status', 6010, '启停流程', 'F', NULL, NULL, 'platform:workflow:process:status', NULL, 2, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6012);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6013, 'workflow:process:remove', 6010, '删除流程', 'F', NULL, NULL, 'platform:workflow:process:remove', NULL, 3, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6013);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6020, 'workflow:todo', 6000, '我的待办', 'C', '/workflow/todo', 'workflow/todo/index', 'platform:workflow:task:todo', 'message', 2, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6020);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6021, 'workflow:task:complete', 6020, '同意', 'F', NULL, NULL, 'platform:workflow:task:complete', NULL, 1, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6021);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6022, 'workflow:task:reject', 6020, '驳回', 'F', NULL, NULL, 'platform:workflow:task:reject', NULL, 2, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6022);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6030, 'workflow:mine', 6000, '我发起的', 'C', '/workflow/mine', 'workflow/mine/index', 'platform:workflow:instance:mine', 'edit', 3, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6030);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6031, 'workflow:instance:start', 6030, '发起流程', 'F', NULL, NULL, 'platform:workflow:instance:start', NULL, 1, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6031);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6032, 'workflow:instance:withdraw', 6030, '撤回', 'F', NULL, NULL, 'platform:workflow:instance:withdraw', NULL, 2, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6032);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6040, 'workflow:done', 6000, '我的已办', 'C', '/workflow/done', 'workflow/done/index', 'platform:workflow:task:done', 'comment', 4, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6040);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'workflow' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

-- ===== V48 workflow / V48__workflow_form.sql =====
-- =====================================================================
-- 迁移 — 工作流动态表单（V48）
-- =====================================================================
-- 范围
--   1. wf_form            表单定义（工作副本，编辑不影响线上）
--   2. wf_form_version    已发布快照（只增不改，历史实例按旧版本渲染）
--   3. wf_instance_form   实例表单快照（发起时定格，表单改版不影响）
--   4. wf_process_def.form_key  流程定义绑定的表单
--   5. 表单管理菜单与权限（6050 段）
--
-- 约定
--   - wf_form.schema_json 是“正在编辑的版本”；发起流程读的是
--     wf_form_version 里 version = wf_form.version 的快照，所以改了没发布不会影响新单。
--   - 字段不拆表：schema_json 是唯一真源，后台不做按字段的 SQL 查询。
--   - 字段 key 直接作为流程变量名（条件分支、会签人都靠它对上）。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

CREATE TABLE wf_form (
  form_id bigint NOT NULL,
  form_key varchar(64) NOT NULL,
  name varchar(64) NOT NULL,
  schema_json CLOB NOT NULL,
  version int NOT NULL DEFAULT 0,
  remark varchar(255) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version_num int NOT NULL DEFAULT 0,
  PRIMARY KEY (form_id),
  CONSTRAINT uk_wf_form_key UNIQUE (form_key)
);
COMMENT ON TABLE wf_form IS '工作流表单定义';
COMMENT ON COLUMN wf_form.schema_json IS '正在编辑的 schema（草稿）';
COMMENT ON COLUMN wf_form.version IS '已发布版本，0 = 从未发布';

CREATE TABLE wf_form_version (
  version_id bigint NOT NULL,
  form_id bigint NOT NULL,
  version int NOT NULL,
  schema_json CLOB NOT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (version_id),
  CONSTRAINT uk_wf_form_version UNIQUE (form_id, version)
);
COMMENT ON TABLE wf_form_version IS '工作流表单发布快照';

CREATE TABLE wf_instance_form (
  id bigint NOT NULL,
  process_instance_id varchar(64) NOT NULL,
  form_key varchar(64) NOT NULL,
  form_version int NOT NULL,
  data_json CLOB NOT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (id),
  CONSTRAINT uk_wf_instance_form UNIQUE (process_instance_id)
);
COMMENT ON TABLE wf_instance_form IS '工作流实例表单快照';
COMMENT ON COLUMN wf_instance_form.data_json IS '发起时填写的原始值';

ALTER TABLE wf_process_def ADD (form_key varchar(64) DEFAULT NULL);
COMMENT ON COLUMN wf_process_def.form_key IS '绑定的表单 key，空 = 无表单';

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6050, 'workflow:form', 6000, '表单管理', 'C', '/workflow/form', 'workflow/form/index', 'platform:workflow:form:list', 'form', 5, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6050);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6051, 'workflow:form:add', 6050, '新增表单', 'F', NULL, NULL, 'platform:workflow:form:add', NULL, 1, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6051);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6052, 'workflow:form:edit', 6050, '编辑表单', 'F', NULL, NULL, 'platform:workflow:form:edit', NULL, 2, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6052);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6053, 'workflow:form:publish', 6050, '发布表单', 'F', NULL, NULL, 'platform:workflow:form:publish', NULL, 3, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6053);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6054, 'workflow:form:remove', 6050, '删除表单', 'F', NULL, NULL, 'platform:workflow:form:remove', NULL, 4, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6054);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'workflow' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

-- ===== V49 workflow / V49__workflow_business.sql =====
-- =====================================================================
-- 迁移 — 工作流业务绑定（V49）
-- =====================================================================
-- 范围
--   wf_business：业务单据与流程实例的绑定，供回调判重与反查
--
-- 约定
--   - 一个业务单据同时只能有一个流程：(business_type, business_id) 唯一。
--   - status：running / completed / rejected / canceled，终态后不再回调（幂等）。
--   - 第一刀（B3）只接 cms_article；其它业务后续复用同一张表。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

CREATE TABLE wf_business (
  id bigint NOT NULL,
  business_type varchar(64) NOT NULL,
  business_id bigint NOT NULL,
  process_key varchar(128) NOT NULL,
  process_instance_id varchar(64) DEFAULT NULL,
  status varchar(20) NOT NULL DEFAULT 'running',
  title varchar(200) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (id),
  CONSTRAINT uk_wf_business UNIQUE (business_type, business_id)
);
COMMENT ON TABLE wf_business IS '工作流业务绑定';
COMMENT ON COLUMN wf_business.business_type IS 'cms_article 等';
COMMENT ON COLUMN wf_business.status IS 'running / completed / rejected / canceled';

CREATE INDEX idx_wf_business_instance ON wf_business (process_instance_id);

-- ===== V50 cms / V50__cms_article_audit.sql =====
-- =====================================================================
-- 迁移 — CMS 文章审核（V50）
-- =====================================================================
-- 范围
--   1. cms_article 增加审核意见与审核时间
--   2. 文章管理菜单增加「提交审核」按钮权限
--
-- 约定
--   - 文章状态新增 '4 = 审核中'（char(1)，不用改表结构）；门户只查 status='1'，
--     审核中天然不可见，门户代码不用动。
--   - 驳回原因要能回看，不能塞 remark 覆盖运营备注，所以单开 audit_comment。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

ALTER TABLE cms_article ADD (audit_comment varchar(500) DEFAULT NULL);
COMMENT ON COLUMN cms_article.audit_comment IS '最近一次审核意见';
ALTER TABLE cms_article ADD (audit_time TIMESTAMP(3) DEFAULT NULL);
COMMENT ON COLUMN cms_article.audit_time IS '最近一次审核时间';

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 3035, 'cms:article:submitAudit', 3030, '提交审核', 'F', NULL, NULL, 'platform:cms:article:submit-audit', NULL, 5, '0', '0', 'cms', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 3035);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'cms' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

-- ===== V51 workflow / V51__workflow_task_claim.sql =====
-- =====================================================================
-- 迁移 — 工作流候选任务（V51）
-- =====================================================================
-- 范围
--   我的待办 → 「认领」按钮权限
--
-- 约定
--   - 任务可以按角色 / 部门派发（BPMN 里 candidateGroups），认领后才归属本人；
--   - 权限码 platform:workflow:task:claim，只给超管授权，其它角色按需勾选；
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6061, 'workflow:task:claim', 6020, '认领任务', 'F', NULL, NULL, 'platform:workflow:task:claim', NULL, 3, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6061);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'workflow' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

-- ===== V52 workflow / V52__workflow_task_return.sql =====
-- =====================================================================
-- 迁移 — 工作流退回（V52）
-- =====================================================================
-- 范围
--   我的待办 → 「退回上一节点」按钮权限
--
-- 约定
--   - 退回 = 回到上一已办节点重新审批，流程继续；驳回 = 整单终止，两者并存。
--   - 只支持串行流程（当前实例只有一个活动任务）。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6060, 'workflow:task:return', 6020, '退回上一节点', 'F', NULL, NULL, 'platform:workflow:task:return', NULL, 4, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6060);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'workflow' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

-- ===== V53 workflow / V53__workflow_message.sql =====
-- =====================================================================
-- 迁移 — 工作流站内信（V53）
-- =====================================================================
-- 范围
--   wf_message：工作流给平台用户的消息（任务到达 / 结果 / 退回 / 催办）
--
-- 约定
--   - 平台目前没有面向后台用户的站内信：sys_notice 是全员公告，
--     mem_message 是会员域，都不能复用，这里按工作流单独落一张表。
--   - 候选组任务不发消息（部门群发是噪音），所以 user_id 一定是具体办理人。
--   - biz_id 存流程实例 ID：Flowable 的实例 ID 是数字字符串，用 varchar 存更稳。
--   - 只存标题与短内容，不做全文；后续需要归档再按 sys.log.keepDays 同款处理。
-- =====================================================================

CREATE TABLE wf_message (
  msg_id bigint NOT NULL,
  user_id bigint NOT NULL,
  msg_type varchar(32) NOT NULL,
  title varchar(128) NOT NULL,
  content varchar(500) NOT NULL,
  biz_type varchar(32) DEFAULT NULL,
  biz_id varchar(64) DEFAULT NULL,
  read_flag char(1) NOT NULL DEFAULT '0',
  read_time TIMESTAMP(3) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (msg_id)
);
COMMENT ON TABLE wf_message IS '工作流站内信';
COMMENT ON COLUMN wf_message.user_id IS '收件人（平台用户）';
COMMENT ON COLUMN wf_message.msg_type IS 'task / result / return / urge';
COMMENT ON COLUMN wf_message.biz_type IS 'instance';
COMMENT ON COLUMN wf_message.biz_id IS '流程实例 ID';
COMMENT ON COLUMN wf_message.read_flag IS '0 未读 / 1 已读';

CREATE INDEX idx_wf_message_user ON wf_message (user_id, read_flag, create_time);
CREATE INDEX idx_wf_message_biz ON wf_message (biz_type, biz_id);

-- ===== V54 workflow / V54__workflow_urge.sql =====
-- =====================================================================
-- 迁移 — 工作流催办（V54）
-- =====================================================================
-- 范围
--   我发起的 → 「催办」按钮权限
--
-- 约定
--   - 只有发起人能催办；实例必须运行中；当前任务必须已认领（指定人）。
--   - 同一实例 30 分钟内只能催一次，靠 wf_message 里 type=urge 的最近一条判断。
--   - 催办写一条 wf_message（收件人=当前办理人）+ 任务意见，时间线能看到。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6062, 'workflow:instance:urge', 6030, '催办', 'F', NULL, NULL, 'platform:workflow:instance:urge', NULL, 3, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6062);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'workflow' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

-- ===== V55 workflow / V55__workflow_delegate.sql =====
-- =====================================================================
-- 迁移 — 工作流委托代理（V55）
-- =====================================================================
-- 范围
--   1. wf_delegate  委托规则（谁在什么时间把审批交给谁）
--   2. 委托设置菜单与权限（6070 段）
--
-- 约定
--   - 一个委托人同一时段只允许一条启用规则（保存时校验时间重叠），避免“按哪条”的歧义。
--   - process_key 为空 = 全部流程；非空 = 只代理指定流程。
--   - 委托不是“把任务踢走”：委托人自己仍能看到，代理人多一个可办入口。
--   - 候选任务不参与委托（没有 assignee，没有“代谁”可言）。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

CREATE TABLE wf_delegate (
  delegate_id bigint NOT NULL,
  delegator_id bigint NOT NULL,
  delegate_user_id bigint NOT NULL,
  start_time TIMESTAMP(3) NOT NULL,
  end_time TIMESTAMP(3) NOT NULL,
  process_key varchar(128) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  remark varchar(255) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (delegate_id)
);
COMMENT ON TABLE wf_delegate IS '工作流委托规则';
COMMENT ON COLUMN wf_delegate.delegator_id IS '委托人';
COMMENT ON COLUMN wf_delegate.delegate_user_id IS '代理人';
COMMENT ON COLUMN wf_delegate.process_key IS '空 = 全部流程';
COMMENT ON COLUMN wf_delegate.status IS '0 启用 / 1 停用';

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6070, 'workflow:delegate', 6000, '委托设置', 'C', '/workflow/delegate', 'workflow/delegate/index', 'platform:workflow:delegate:list', 'connection', 6, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6070);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6071, 'workflow:delegate:add', 6070, '新增委托', 'F', NULL, NULL, 'platform:workflow:delegate:add', NULL, 1, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6071);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6072, 'workflow:delegate:edit', 6070, '编辑委托', 'F', NULL, NULL, 'platform:workflow:delegate:edit', NULL, 2, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6072);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6073, 'workflow:delegate:status', 6070, '启停委托', 'F', NULL, NULL, 'platform:workflow:delegate:status', NULL, 3, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6073);

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) SELECT 6074, 'workflow:delegate:remove', 6070, '删除委托', 'F', NULL, NULL, 'platform:workflow:delegate:remove', NULL, 4, '0', '0', 'workflow', CURRENT_TIMESTAMP, '0', 0 WHERE NOT EXISTS (SELECT 1 FROM sys_menu WHERE menu_id = 6074);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.module_code = 'workflow' AND NOT EXISTS (SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id);

CREATE INDEX idx_wf_delegate_agent ON wf_delegate (delegate_user_id, status, start_time);
CREATE INDEX idx_wf_delegate_owner ON wf_delegate (delegator_id, status);

-- ===== V56 workflow / V56__workflow_simple_model.sql =====
-- 简易设计器：保存 simpleModel JSON，便于回显与再次编辑
ALTER TABLE wf_process_def ADD (simple_model CLOB NULL);
COMMENT ON COLUMN wf_process_def.simple_model IS '简易设计器模型 JSON；为空表示专业模式创建';

-- ===== V202612261200 file / V202612261200__file_folder.sql =====
-- =====================================================================
-- 凌霄 · 文件库：目录与文件归属目录
-- =====================================================================
-- 文件库用一级目录归类；sys_file.folder_id 记录文件归属，0 表示未分类。
-- 文件类型（图片 / 视频 / 音频 / 文档 / 其他）按 ext 归类，不加列。
-- =====================================================================

CREATE TABLE sys_file_folder (
  folder_id bigint NOT NULL,
  parent_id bigint NOT NULL DEFAULT 0,
  name varchar(100) NOT NULL,
  sort int NOT NULL DEFAULT 0,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (folder_id)
);
COMMENT ON TABLE sys_file_folder IS '文件目录';
COMMENT ON COLUMN sys_file_folder.parent_id IS '父目录ID，0 表示一级目录';
COMMENT ON COLUMN sys_file_folder.name IS '目录名称';
COMMENT ON COLUMN sys_file_folder.sort IS '排序值，越小越靠前';

ALTER TABLE sys_file ADD (folder_id bigint NOT NULL DEFAULT 0);
COMMENT ON COLUMN sys_file.folder_id IS '所属目录ID，0 表示未分类';

CREATE INDEX idx_file_folder ON sys_file (folder_id);

CREATE INDEX idx_file_folder_parent ON sys_file_folder (parent_id);

-- ===== V202612261201 file / V202612261201__file_library_perms.sql =====
-- =====================================================================
-- 凌霄 · 文件库按钮权限（目录管理 + 移动文件）
-- =====================================================================
-- 挂在「文件中心」（menu_id=18）下，不进侧边栏：
--   platform:file:folder:add     新建目录
--   platform:file:folder:edit    重命名目录
--   platform:file:folder:delete  删除目录
--   platform:file:move           移动文件到目录
-- 裁剪沿用 platform:file:upload（会生成一份新文件）。
-- =====================================================================

INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1803, 'file:folder:add', 18, '新建目录', 'F', NULL, NULL, 'platform:file:folder:add', NULL, 3, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1804, 'file:folder:edit', 18, '重命名目录', 'F', NULL, NULL, 'platform:file:folder:edit', NULL, 4, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1805, 'file:folder:delete', 18, '删除目录', 'F', NULL, NULL, 'platform:file:folder:delete', NULL, 5, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);
INSERT INTO sys_menu (menu_id, menu_key, parent_id, menu_name, menu_type, path, component, perms, icon, order_num, visible, status, module_code, create_time, del_flag, version) VALUES (1806, 'file:move', 18, '移动文件', 'F', NULL, NULL, 'platform:file:move', NULL, 6, '0', '0', 'file', CURRENT_TIMESTAMP, '0', 0);

INSERT INTO sys_role_menu (role_id, menu_id) SELECT 1, m.menu_id FROM sys_menu m WHERE m.menu_id IN (1803, 1804, 1805, 1806) AND NOT EXISTS ( SELECT 1 FROM sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.menu_id );
