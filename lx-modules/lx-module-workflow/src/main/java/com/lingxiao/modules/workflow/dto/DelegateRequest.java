package com.lingxiao.modules.workflow.dto;

import com.fasterxml.jackson.annotation.JsonFormat;
import lombok.Data;

import javax.validation.constraints.NotNull;
import java.time.LocalDateTime;

/**
 * 委托规则新增 / 编辑请求。
 */
@Data
public class DelegateRequest {

    @NotNull(message = "{valid.workflow.delegate.user.required}")
    private Long delegateUserId;

    @NotNull(message = "{valid.workflow.delegate.start.required}")
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime startTime;

    @NotNull(message = "{valid.workflow.delegate.end.required}")
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime endTime;

    /** 空 = 全部流程 */
    private String processKey;

    private String remark;
}