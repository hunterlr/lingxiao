package com.lingxiao.modules.cms.dto;

import lombok.Data;

import javax.validation.constraints.NotNull;

/**
 * 提交审核请求：指定一位审核人。
 *
 * <p>B3 只有单级审核，审批人放在这里；多级或角色审批等后续刀再做。</p>
 */
@Data
public class CmsAuditRequest {

    @NotNull(message = "{valid.cms.article.approver.required}")
    private Long approver;

    private String approverName;
}