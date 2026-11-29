package com.lingxiao.modules.workflow.spi;

/**
 * 业务侧回调：工作流只负责“流程走到哪”，业务状态由业务模块自己改。
 *
 * <p>实现类放在业务模块（如 CMS 的文章审核），工作流模块只按 {@link #businessType()}
 * 找实现；工作流模块本身不依赖任何业务模块。</p>
 *
 * <p>所有回调都在办理任务的同一个事务里执行，抛异常会连带任务一起回滚——
 * 宁可让审批人重试，也不能出现“流程通过、内容没上线”。</p>
 */
public interface WorkflowBusinessHandler {

    /** 业务类型标识，与 wf_business.business_type 一致，例如 cms_article */
    String businessType();

    /** 待办 / 实例列表里显示的标题；取不到时返回 null */
    String titleOf(String businessId);

    /** 流程已启动（业务方通常在启动前就改好了状态，这里用于补记录） */
    void onStarted(String businessId, String processInstanceId);

    /** 流程正常结束：result = approved / rejected，comment 为最后一条审批意见 */
    void onFinished(String businessId, String result, String comment);

    /** 流程被撤回 */
    void onCanceled(String businessId, String reason);
}