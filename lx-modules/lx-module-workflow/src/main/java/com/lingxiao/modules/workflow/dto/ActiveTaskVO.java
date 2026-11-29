package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;

/**
 * 运行中的任务摘要：通知、催办、委托都用它，避免各处再查一次引擎。
 */
@Data
public class ActiveTaskVO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String taskId;

    private String taskName;

    /** 候选任务为空 */
    private String assignee;

    private String processName;

    private String title;

    private String initiatorName;
}