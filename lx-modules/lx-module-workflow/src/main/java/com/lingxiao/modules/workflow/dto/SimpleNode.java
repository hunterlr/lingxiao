package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;
import java.util.List;

/**
 * 简易设计器节点。
 *
 * <p>{@code type} 取值：{@code start} / {@code approver} / {@code condition} / {@code end}。
 * 审批节点用 {@code strategy + value}，条件节点用 {@code branches}。</p>
 */
@Data
public class SimpleNode implements Serializable {

    private static final long serialVersionUID = 1L;

    private String type;

    private String name;

    /** 审批人策略：user / initiator / role / dept / deptLeader / post / expression。 */
    private String strategy;

    /** 策略值：用户 ID、变量名、角色 / 部门 / 岗位 ID、或 ${...} 表达式。 */
    private String value;

    /** 条件分支，仅 condition 节点使用。 */
    private List<SimpleBranch> branches;
}