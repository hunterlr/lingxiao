package com.lingxiao.modules.workflow.spi;

import com.lingxiao.common.core.domain.PageResult;
import com.lingxiao.modules.workflow.dto.ActiveTaskVO;
import com.lingxiao.modules.workflow.dto.DeploymentInfo;
import com.lingxiao.modules.workflow.dto.InstanceDetailVO;
import com.lingxiao.modules.workflow.dto.InstanceVO;
import com.lingxiao.modules.workflow.dto.StartProcessCmd;
import com.lingxiao.modules.workflow.dto.TaskVO;

import java.util.List;

/**
 * 工作流引擎 SPI。
 *
 * <p>业务代码只依赖本接口，不直接注入 Flowable 的 {@code RuntimeService} /
 * {@code TaskService}。换引擎时只改 {@code FlowableWorkflowEngine}。</p>
 *
 * <p>第三刀起任务支持两种归属：指定人（assignee）与候选组（角色 / 部门）。
 * 候选任务的办理需要先认领，因此办理类方法都要带 {@code groupKeys}——
 * 它由 {@link WorkflowIdentityProvider} 提供，引擎不自己查组织数据。</p>
 */
public interface WorkflowEngine {

    /** 部署 BPMN，返回引擎给出的部署信息。 */
    DeploymentInfo deploy(String resourceName, byte[] bpmn);

    /** 删除部署（级联删流程定义）；调用前必须确认没有运行中实例。 */
    void deleteDeployment(String deploymentId);

    /** 读取部署里的 BPMN 原文；设计器回显用。 */
    String bpmnXml(String deploymentId, String resourceName);

    /** 某流程 key 的运行中实例数。 */
    long countRunning(String processKey);

    /** 发起流程，返回 processInstanceId。 */
    String start(StartProcessCmd cmd);

    /** 实例当前的活动任务（含候选任务，assignee 为空）；通知与催办用。 */
    List<ActiveTaskVO> activeTasks(String processInstanceId);

    /** 任务所属的流程实例 ID；任务不存在时抛业务异常。 */
    String processInstanceIdOfTask(String taskId);

    /** 认领候选任务；已被他人认领时拒绝。 */
    void claim(String taskId, Long userId, List<String> groupKeys);

    /** 同意：未认领的先认领，再写意见并完成任务。 */
    void complete(String taskId, Long userId, List<String> groupKeys, String comment);

    /** 驳回：写意见并终止流程（驳回即终止）。 */
    void reject(String taskId, Long userId, List<String> groupKeys, String comment);

    /** 退回上一已办节点：只支持串行（只有一个活动任务）的流程。 */
    void returnToPrevious(String taskId, Long userId, List<String> groupKeys, String comment);

    /** 任务当前 assignee；候选任务返回 null。 */
    String taskAssignee(String taskId);

    /** 任务所属流程定义 key。 */
    String taskProcessKey(String taskId);

    /** 改写任务 assignee（委托代办用）：当前 assignee 必须等于预期值。 */
    void assignTask(String taskId, Long expectedAssignee, Long newAssignee);

    /** 往任务上写一条意见（催办等系统动作留痕用）。 */
    void addComment(String taskId, String comment);

    /** 撤回：仅发起人，且还没有任何任务被办理过。 */
    void withdraw(String processInstanceId, Long userId);

    PageResult<TaskVO> pageTodo(Long userId, List<String> groupKeys, String keyword, long pageNum, long pageSize);

    PageResult<TaskVO> pageDone(Long userId, String keyword, long pageNum, long pageSize);

    PageResult<InstanceVO> pageMine(Long userId, String keyword, long pageNum, long pageSize);

    InstanceDetailVO detail(String processInstanceId);
}