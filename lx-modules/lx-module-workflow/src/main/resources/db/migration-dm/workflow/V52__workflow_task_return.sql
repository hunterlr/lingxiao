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
