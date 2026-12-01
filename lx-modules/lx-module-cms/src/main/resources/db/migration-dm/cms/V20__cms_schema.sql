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
