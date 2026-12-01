package com.lingxiao.modules.workflow.spi;

import com.lingxiao.modules.workflow.dto.WorkflowUserVO;

import java.util.List;

/**
 * 身份桥：把平台的组织数据翻译成流程引擎认识的“候选组”。
 *
 * <p>工作流模块不依赖 system 模块，实现类放在组合根（{@code lx-boot}），
 * 读 {@code sys_user_role} / {@code sys_dept_closure}；桥不存在时退化为
 * “只能按 assignee 派发”，已有流程不受影响。</p>
 *
 * <p>组键约定：{@code role:{roleId}}、{@code dept:{deptId}}；部门按键的部门
 * 及整棵子树解释，所以用户的候选组要包含自己部门的全部祖先。</p>
 */
public interface WorkflowIdentityProvider {

    /** 用户匹配候选任务时使用的组键：角色 + 所在部门的全部祖先。 */
    List<String> candidateGroupsOf(Long userId);

    /** 组键的可读名称，例如 role:1 → 角色「超级管理员」；解析不了返回原键。 */
    String describeGroup(String groupKey);

    /** 用户显示名，取不到返回 null。 */
    String displayNameOf(Long userId);

    /**
     * 发起流程时按账号 / 昵称搜索用户（只返回启用且未删除的）。
     *
     * @param keyword 关键字，可空表示取前 N 个
     * @param limit   上限，实现方需自行裁剪（建议 20 以内）
     */
    List<WorkflowUserVO> searchUsers(String keyword, int limit);
}