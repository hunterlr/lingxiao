package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;

/**
 * 发起流程时选择审批人用的轻量用户选项。
 *
 * <p>只暴露 id / 账号 / 昵称 / 部门名；{@code userId} 用字符串返回，
 * 避免前端 JS 把 19 位雪花 ID 截断。查询走身份桥，工作流模块不直接依赖 system。</p>
 */
@Data
public class WorkflowUserVO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String userId;

    private String username;

    private String nickname;

    private String deptName;
}