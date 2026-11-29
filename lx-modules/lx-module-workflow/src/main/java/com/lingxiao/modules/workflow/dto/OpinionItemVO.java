package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;

/**
 * 意见汇总里的一条：某个人在某次办理时留下的结论。
 */
@Data
public class OpinionItemVO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String assignee;

    private String assigneeName;

    /** 同意 / 驳回 / 退回 / 撤回 / 未办理 / 待办理 */
    private String action;

    private String comment;

    private String time;
}