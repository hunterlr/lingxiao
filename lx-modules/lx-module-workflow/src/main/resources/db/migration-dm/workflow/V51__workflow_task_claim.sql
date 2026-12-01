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
