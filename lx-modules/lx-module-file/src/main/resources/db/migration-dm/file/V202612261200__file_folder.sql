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
