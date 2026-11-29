package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.util.HashMap;
import java.util.Map;

/**
 * 业务模块发起审批的请求（内部调用，不直接暴露给前端表单）。
 *
 * <p>与 {@link StartProcessRequest} 的区别：没有动态表单校验，变量由业务模块
 * 自己保证；流程 key 也由业务模块指定。</p>
 */
@Data
public class StartBusinessRequest {

    /** cms_article */
    private String businessType;

    private Long businessId;

    private String processKey;

    /** 实例列表里显示的业务标题 */
    private String title;

    /** 流程变量（审批人、金额等），不经表单校验 */
    private Map<String, Object> variables = new HashMap<>();

    /** 用户 ID → 姓名，详情页显示审批人用 */
    private Map<String, String> assigneeNames = new HashMap<>();
}