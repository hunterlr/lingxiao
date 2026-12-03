-- 简易设计器：保存 simpleModel JSON，便于回显与再次编辑
ALTER TABLE wf_process_def
    ADD COLUMN simple_model LONGTEXT NULL COMMENT '简易设计器模型 JSON；为空表示专业模式创建' AFTER form_key;