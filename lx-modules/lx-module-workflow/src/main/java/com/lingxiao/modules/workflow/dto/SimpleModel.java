package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;
import java.util.ArrayList;
import java.util.List;

/**
 * 简易设计器模型：发起 / 审批 / 条件 / 结束，按顺序组成一棵节点树。
 *
 * <p>只用于简易设计器自己的保存与回显；部署时由后端转成 BPMN，
 * 不反解外部 BPMN。</p>
 */
@Data
public class SimpleModel implements Serializable {

    private static final long serialVersionUID = 1L;

    /** 流程标识，同时作为 BPMN process id。 */
    private String processKey;

    /** 流程名称。 */
    private String name;

    /** 绑定的表单标识；条件字段与“发起人自选”都要用它校验。 */
    private String formKey;

    /** 分类。 */
    private String categoryKey;

    /** 说明。 */
    private String remark;

    /** 节点树，第一个必须是 start，最后一个必须是 end。 */
    private List<SimpleNode> nodes = new ArrayList<>();
}