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
