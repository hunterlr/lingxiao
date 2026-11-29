package com.lingxiao.modules.workflow.dto;

import com.fasterxml.jackson.annotation.JsonFormat;
import lombok.Data;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 委托规则列表行：委托人 / 代理人姓名与流程名由服务层补全。
 */
@Data
public class DelegateVO implements Serializable {

    private static final long serialVersionUID = 1L;

    private Long delegateId;

    private Long delegatorId;

    private String delegatorName;

    private Long delegateUserId;

    private String delegateUserName;

    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime startTime;

    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime endTime;

    private String processKey;

    private String processName;

    private String status;

    /** 当前时间是否在区间内且启用 */
    private boolean active;

    /** 我在这条规则里是委托人还是代理人：owner / agent */
    private String role;

    private String remark;
}