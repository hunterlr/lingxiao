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
