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
