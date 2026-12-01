-- =====================================================================
-- 迁移 — 工作流站内信（V53）
-- =====================================================================
-- 范围
--   wf_message：工作流给平台用户的消息（任务到达 / 结果 / 退回 / 催办）
--
-- 约定
--   - 平台目前没有面向后台用户的站内信：sys_notice 是全员公告，
--     mem_message 是会员域，都不能复用，这里按工作流单独落一张表。
--   - 候选组任务不发消息（部门群发是噪音），所以 user_id 一定是具体办理人。
--   - biz_id 存流程实例 ID：Flowable 的实例 ID 是数字字符串，用 varchar 存更稳。
--   - 只存标题与短内容，不做全文；后续需要归档再按 sys.log.keepDays 同款处理。
-- =====================================================================

CREATE TABLE wf_message (
  msg_id bigint NOT NULL,
  user_id bigint NOT NULL,
  msg_type varchar(32) NOT NULL,
  title varchar(128) NOT NULL,
  content varchar(500) NOT NULL,
  biz_type varchar(32) DEFAULT NULL,
  biz_id varchar(64) DEFAULT NULL,
  read_flag char(1) NOT NULL DEFAULT '0',
  read_time TIMESTAMP(3) DEFAULT NULL,
  create_time TIMESTAMP(3) NOT NULL,
  PRIMARY KEY (msg_id)
);
COMMENT ON TABLE wf_message IS '工作流站内信';
COMMENT ON COLUMN wf_message.user_id IS '收件人（平台用户）';
COMMENT ON COLUMN wf_message.msg_type IS 'task / result / return / urge';
COMMENT ON COLUMN wf_message.biz_type IS 'instance';
COMMENT ON COLUMN wf_message.biz_id IS '流程实例 ID';
COMMENT ON COLUMN wf_message.read_flag IS '0 未读 / 1 已读';

CREATE INDEX idx_wf_message_user ON wf_message (user_id, read_flag, create_time);
CREATE INDEX idx_wf_message_biz ON wf_message (biz_type, biz_id);
