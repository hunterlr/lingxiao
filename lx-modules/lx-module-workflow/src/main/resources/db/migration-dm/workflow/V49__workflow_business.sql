-- =====================================================================
-- 迁移 — 工作流业务绑定（V49）
-- =====================================================================
-- 范围
--   wf_business：业务单据与流程实例的绑定，供回调判重与反查
--
-- 约定
--   - 一个业务单据同时只能有一个流程：(business_type, business_id) 唯一。
--   - status：running / completed / rejected / canceled，终态后不再回调（幂等）。
--   - 第一刀（B3）只接 cms_article；其它业务后续复用同一张表。
--   - 幂等插入用 INSERT ... SELECT ... WHERE NOT EXISTS。
-- =====================================================================

CREATE TABLE wf_business (
  id bigint NOT NULL,
  business_type varchar(64) NOT NULL,
  business_id bigint NOT NULL,
  process_key varchar(128) NOT NULL,
  process_instance_id varchar(64) DEFAULT NULL,
  status varchar(20) NOT NULL DEFAULT 'running',
  title varchar(200) DEFAULT NULL,
  create_by bigint DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  update_time TIMESTAMP(3) DEFAULT NULL,
  PRIMARY KEY (id),
  CONSTRAINT uk_wf_business UNIQUE (business_type, business_id)
);
COMMENT ON TABLE wf_business IS '工作流业务绑定';
COMMENT ON COLUMN wf_business.business_type IS 'cms_article 等';
COMMENT ON COLUMN wf_business.status IS 'running / completed / rejected / canceled';

CREATE INDEX idx_wf_business_instance ON wf_business (process_instance_id);
