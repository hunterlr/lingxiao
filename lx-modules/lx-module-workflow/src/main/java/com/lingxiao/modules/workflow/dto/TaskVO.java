package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 待办 / 已办列表行。
 *
 * <p>标题与发起人来自流程变量，办理人姓名来自变量（发起时随请求写入），
 * 详情页不再回查 sys_user。</p>
 */
@Data
public class TaskVO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String taskId;

    private String taskName;

    private String processInstanceId;

    private String processKey;

    private String processName;

    private String title;

    private String initiator;

    private String initiatorName;

    private String assignee;

    private String assigneeName;

    private LocalDateTime createTime;

    /** 已办时间；待办为 null */
    private LocalDateTime endTime;

    private String comment;

    /** true = 已认领（有 assignee）；false = 候选任务，等人认领 */
    private Boolean claimed;

    /** 候选组原始键：role:1 / dept:3 */
    private java.util.List<String> candidateGroups;

    /** 候选组可读名称，由运行层补全 */
    private java.util.List<String> candidateLabels;

    /** 代办：原办理人（委托人）ID；为空表示不是代办 */
    private String delegatedFrom;

    /** 代办：委托人姓名 */
    private String delegatedFromName;
}