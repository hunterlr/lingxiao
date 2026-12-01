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
