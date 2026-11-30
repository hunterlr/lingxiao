-- =====================================================================
-- 凌霄 · 文件模块表结构（v1.0）
-- =====================================================================
-- 平台后台域，不带 tenant_id。
-- 三个名字分离：
--   original_name 上传原始名，不可改
--   display_name  展示名，可改
--   file_name     存储名 UUID，不可改
-- =====================================================================

CREATE TABLE sys_file (
  file_id bigint NOT NULL,
  group_id bigint DEFAULT NULL,
  storage varchar(32) NOT NULL DEFAULT 'local',
  bucket varchar(128) DEFAULT NULL,
  path varchar(500) NOT NULL,
  url varchar(1000) NOT NULL,
  original_name varchar(255) NOT NULL,
  display_name varchar(255) DEFAULT NULL,
  file_name varchar(255) NOT NULL,
  ext varchar(32) DEFAULT NULL,
  mime varchar(128) DEFAULT NULL,
  size bigint NOT NULL DEFAULT 0,
  hash char(64) DEFAULT NULL,
  width int DEFAULT NULL,
  height int DEFAULT NULL,
  duration int DEFAULT NULL,
  thumb_path varchar(500) DEFAULT NULL,
  biz_type varchar(64) DEFAULT NULL,
  remark varchar(500) DEFAULT NULL,
  ref_count int NOT NULL DEFAULT 0,
  derived_from bigint DEFAULT NULL,
  status char(1) NOT NULL DEFAULT '0',
  uploader_id bigint DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  update_by bigint DEFAULT NULL,
  update_time timestamp(3) DEFAULT NULL,
  del_flag char(1) NOT NULL DEFAULT '0',
  version int NOT NULL DEFAULT 0,
  PRIMARY KEY (file_id)
);
COMMENT ON TABLE sys_file IS '文件主表';
COMMENT ON COLUMN sys_file.storage IS 'local/minio/oss/cos/s3';
COMMENT ON COLUMN sys_file.path IS '相对存储路径';
COMMENT ON COLUMN sys_file.url IS '访问地址';
COMMENT ON COLUMN sys_file.original_name IS '上传原始名，不可改';
COMMENT ON COLUMN sys_file.display_name IS '当前展示名，可改；空则回退 original_name';
COMMENT ON COLUMN sys_file.file_name IS '存储名 UUID，不可改';
COMMENT ON COLUMN sys_file.hash IS 'SHA-256';
COMMENT ON COLUMN sys_file.duration IS '视频秒数';
COMMENT ON COLUMN sys_file.thumb_path IS '缩略图路径';
COMMENT ON COLUMN sys_file.biz_type IS '业务场景';
COMMENT ON COLUMN sys_file.remark IS '人可读描述';
COMMENT ON COLUMN sys_file.derived_from IS '衍生来源 file_id';

CREATE TABLE sys_file_name_log (
  id bigint NOT NULL,
  file_id bigint NOT NULL,
  old_name varchar(255) NOT NULL,
  new_name varchar(255) NOT NULL,
  operator_id bigint DEFAULT NULL,
  operator_name varchar(64) DEFAULT NULL,
  create_time timestamp(3) NOT NULL,
  PRIMARY KEY (id)
);
COMMENT ON TABLE sys_file_name_log IS '文件改名历史';

CREATE INDEX idx_file_hash ON sys_file (hash);
CREATE INDEX idx_file_biz ON sys_file (biz_type);
CREATE INDEX idx_file_uploader ON sys_file (uploader_id);
CREATE INDEX idx_file_time ON sys_file (create_time);
CREATE INDEX idx_file_name_log ON sys_file_name_log (file_id, create_time);
