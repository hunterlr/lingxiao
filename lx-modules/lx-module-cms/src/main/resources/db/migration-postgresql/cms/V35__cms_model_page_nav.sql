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

ALTER TABLE cms_category ADD COLUMN model_id bigint DEFAULT NULL;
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
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  options_json text,
  validation_json varchar(1000) DEFAULT NULL,
  is_list char(1) NOT NULL DEFAULT '0',
  is_search char(1) NOT NULL DEFAULT '0',
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  ext_json text,
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  content text,
  template varchar(100) DEFAULT NULL,
  seo_title varchar(200) DEFAULT NULL,
  seo_keywords varchar(255) DEFAULT NULL,
  seo_description varchar(500) DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  publish_time timestamp(3) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  content text,
  cover varchar(255) DEFAULT NULL,
  link_url varchar(500) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  start_time timestamp(3) DEFAULT NULL,
  end_time timestamp(3) DEFAULT NULL,
  sort int NOT NULL DEFAULT 0,
  status char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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
  expire_time timestamp(3) NOT NULL,
  used char(1) NOT NULL DEFAULT '0',
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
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

INSERT INTO cms_model (model_id, site_id, model_key, model_name, model_type, built_in, status, sort, create_time, del_flag, version, remark) SELECT (floor(random() * 9007199254740991))::bigint, s.site_id, 'article', '文章', 'article', '1', '0', 1, now(), '0', 0, '内置模型：文章' FROM cms_site s WHERE NOT EXISTS ( SELECT 1 FROM cms_model m WHERE m.site_id = s.site_id AND m.model_key = 'article' );

INSERT INTO cms_model (model_id, site_id, model_key, model_name, model_type, built_in, status, sort, create_time, del_flag, version, remark) SELECT (floor(random() * 9007199254740991))::bigint, s.site_id, 'gallery', '图集', 'gallery', '1', '0', 2, now(), '0', 0, '内置模型：图集' FROM cms_site s WHERE NOT EXISTS ( SELECT 1 FROM cms_model m WHERE m.site_id = s.site_id AND m.model_key = 'gallery' );

INSERT INTO cms_model (model_id, site_id, model_key, model_name, model_type, built_in, status, sort, create_time, del_flag, version, remark) SELECT (floor(random() * 9007199254740991))::bigint, s.site_id, 'page', '单页', 'page', '1', '0', 3, now(), '0', 0, '内置模型：单页' FROM cms_site s WHERE NOT EXISTS ( SELECT 1 FROM cms_model m WHERE m.site_id = s.site_id AND m.model_key = 'page' );

-- 文章模型：副标题、SEO 关键词 / 描述
INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'subtitle', '副标题', 'text', '0', NULL, NULL, NULL, '0', '0', 1, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'article' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'subtitle');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'seoKeywords', 'SEO 关键词', 'text', '0', NULL, NULL, NULL, '0', '0', 2, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'article' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'seoKeywords');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'seoDescription', 'SEO 描述', 'textarea', '0', NULL, NULL, NULL, '0', '0', 3, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'article' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'seoDescription');

-- 图集模型：图片列表、摄影师、拍摄日期
INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'images', '图集图片', 'images', '1', NULL, NULL, NULL, '1', '0', 1, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'gallery' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'images');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'photographer', '摄影师', 'text', '0', NULL, NULL, NULL, '0', '0', 2, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'gallery' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'photographer');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'shotAt', '拍摄日期', 'date', '0', NULL, NULL, NULL, '0', '0', 3, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'gallery' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'shotAt');

-- 单页模型：副标题、联系方式
INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'subtitle', '副标题', 'text', '0', NULL, NULL, NULL, '0', '0', 1, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'page' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'subtitle');

INSERT INTO cms_model_field (field_id, model_id, site_id, field_key, field_name, field_type, is_required, default_value, options_json, validation_json, is_list, is_search, sort, status, create_time, del_flag, version) SELECT (floor(random() * 9007199254740991))::bigint, m.model_id, m.site_id, 'contact', '联系方式', 'textarea', '0', NULL, NULL, NULL, '0', '0', 2, '0', now(), '0', 0 FROM cms_model m WHERE m.model_key = 'page' AND NOT EXISTS (SELECT 1 FROM cms_model_field f WHERE f.model_id = m.model_id AND f.field_key = 'contact');

-- 旧栏目回填文章模型；新栏目由后台选择文章 / 图集模型。
UPDATE cms_category c SET model_id = m.model_id FROM cms_model m WHERE m.site_id = c.site_id AND m.model_key = 'article' AND c.model_id IS NULL;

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
