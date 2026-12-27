-- 简易设计器：保存 simpleModel JSON，便于回显与再次编辑
ALTER TABLE wf_process_def ADD (simple_model CLOB NULL);
COMMENT ON COLUMN wf_process_def.simple_model IS '简易设计器模型 JSON；为空表示专业模式创建';
