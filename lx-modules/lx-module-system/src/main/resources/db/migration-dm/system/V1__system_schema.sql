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
