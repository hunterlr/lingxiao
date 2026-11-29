package com.lingxiao.modules.workflow.service;

import com.lingxiao.common.core.domain.PageResult;
import com.lingxiao.common.core.enums.ErrorCode;
import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.dto.ActiveTaskVO;
import com.lingxiao.modules.workflow.dto.FormSchema;
import com.lingxiao.modules.workflow.dto.InstanceDetailVO;
import com.lingxiao.modules.workflow.dto.InstanceFormVO;
import com.lingxiao.modules.workflow.dto.InstanceVO;
import com.lingxiao.modules.workflow.dto.StartProcessCmd;
import com.lingxiao.modules.workflow.dto.StartProcessRequest;
import com.lingxiao.modules.workflow.dto.TaskVO;
import com.lingxiao.modules.workflow.entity.WfForm;
import com.lingxiao.modules.workflow.entity.WfProcessDef;
import com.lingxiao.modules.workflow.spi.WorkflowEngine;
import com.lingxiao.modules.workflow.spi.WorkflowIdentityProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * 运行时服务：发起、待办 / 已办 / 我发起的、详情、同意 / 驳回 / 退回 / 撤回 / 催办。
 *
 * <p>发起时按流程绑定的表单校验取值、定格实例快照，再把校验后的值写进流程变量。
 * 业务校验（流程停用、表单未发布、催办权限）在这里；越权校验在引擎层。</p>
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfRuntimeService {

    /** 催办间隔：同一实例 30 分钟一次，防止刷屏 */
    private static final long URGE_INTERVAL_MINUTES = 30;

    private final WfProcessService processService;

    private final WfFormService formService;

    private final WfFormValidator validator;

    private final WorkflowEngine engine;

    private final WfBusinessService businessService;

    private final WfMessageService messageService;

    private final WfDelegateService delegateService;

    /** 身份桥可能不存在（未接入 system 数据），此时只按 assignee 查 */
    private final ObjectProvider<WorkflowIdentityProvider> identityProvider;

    /**
     * 发起流程：校验表单 → 启动实例 → 落实例表单快照 → 通知第一个办理人，同一事务。
     */
    @Transactional(rollbackFor = Exception.class)
    public String start(StartProcessRequest request, Long userId, String userName) {
        WfProcessDef def = processService.mustGetActive(request.getProcessKey());

        WfForm form = formService.mustPublished(def.getFormKey());
        FormSchema schema = form == null ? new FormSchema() : formService.schemaOf(form, form.getVersion());
        boolean hasFormData = request.getFormData() != null && !request.getFormData().isEmpty();
        if (form == null && hasFormData) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "这个流程没有绑定表单，不能提交表单值");
        }

        Map<String, Object> formValues = validator.validate(schema, request.getFormData());
        Map<String, Object> variables = new LinkedHashMap<>(formValues);
        // 系统键后写，防止表单字段覆盖发起人信息（字段定义时已禁止使用保留名）
        variables.put("title", request.getTitle());
        variables.put("remark", request.getRemark());
        variables.put("initiator", userId);
        variables.put("initiatorName", userName);
        variables.put("assigneeNames", request.getAssigneeNames() == null
                ? new HashMap<String, String>() : request.getAssigneeNames());

        StartProcessCmd cmd = new StartProcessCmd();
        cmd.setProcessKey(def.getProcessKey());
        cmd.setBusinessKey("manual:" + UUID.randomUUID().toString().replace("-", ""));
        cmd.setUserId(userId);
        cmd.setTitle(request.getTitle());
        cmd.setRemark(request.getRemark());
        cmd.setVariables(variables);
        String processInstanceId = engine.start(cmd);

        if (form != null) {
            formService.saveInstanceForm(processInstanceId, form, form.getVersion(),
                    formService.toJson(formValues));
        }
        notifyActiveTasks(processInstanceId, null);
        return processInstanceId;
    }

    /** 发起页用：取流程绑定的表单定义；没绑定返回 null。 */
    public Map<String, Object> formOfProcess(String processKey) {
        WfProcessDef def = processService.mustGetActive(processKey);
        WfForm form = formService.mustPublished(def.getFormKey());
        if (form == null) {
            return null;
        }
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("formKey", form.getFormKey());
        result.put("formName", form.getName());
        result.put("formVersion", form.getVersion());
        result.put("schema", formService.schemaOf(form, form.getVersion()));
        return result;
    }

    /** 详情抽屉用：实例表单快照（可能是 null）。 */
    public InstanceFormVO instanceForm(String processInstanceId) {
        if (!StringUtils.hasText(processInstanceId)) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "流程实例 ID 不能为空");
        }
        return formService.instanceForm(processInstanceId);
    }

    public PageResult<TaskVO> todo(Long userId, String keyword, long pageNum, long pageSize) {
        List<String> groups = candidateGroupsOf(userId);
        long current = Math.max(pageNum, 1);
        long size = Math.min(Math.max(pageSize, 1), 100);
        PageResult<TaskVO> page = engine.pageTodo(userId, groups, keyword, current, size);

        // 委托：把“我代办的委托人任务”并进来（委托不是踢走，委托人自己仍可见）
        List<Long> delegators = delegateService.activeDelegatorIds(userId);
        if (!delegators.isEmpty()) {
            long total = page.getTotal();
            List<TaskVO> merged = new ArrayList<>(page.getRecords());
            int fetch = (int) Math.min(current * size, 100);
            for (Long delegator : delegators) {
                PageResult<TaskVO> sub = engine.pageTodo(delegator, candidateGroupsOf(delegator), keyword, 1, fetch);
                total += sub.getTotal();
                for (TaskVO row : sub.getRecords()) {
                    if (!StringUtils.hasText(row.getAssignee())) {
                        continue;
                    }
                    if (!delegateService.canActAs(userId, delegator, row.getProcessKey())) {
                        continue;
                    }
                    row.setDelegatedFrom(String.valueOf(delegator));
                    row.setDelegatedFromName(delegateService.displayNameOf(delegator));
                    merged.add(row);
                }
            }
            Map<String, TaskVO> unique = new LinkedHashMap<>();
            for (TaskVO row : merged) {
                unique.putIfAbsent(row.getTaskId(), row);
            }
            List<TaskVO> sorted = new ArrayList<>(unique.values());
            sorted.sort((a, b) -> {
                if (a.getCreateTime() == null) return 1;
                if (b.getCreateTime() == null) return -1;
                return b.getCreateTime().compareTo(a.getCreateTime());
            });
            int from = (int) Math.min((current - 1) * size, sorted.size());
            int to = (int) Math.min(from + size, sorted.size());
            page = PageResult.of(total, current, size, new ArrayList<>(sorted.subList(from, to)));
        }
        for (TaskVO row : page.getRecords()) {
            List<String> labels = new ArrayList<>();
            if (row.getCandidateGroups() != null) {
                for (String group : row.getCandidateGroups()) {
                    WorkflowIdentityProvider provider = identityProvider.getIfAvailable();
                    labels.add(provider == null ? group : provider.describeGroup(group));
                }
            }
            row.setCandidateLabels(labels);
        }
        return page;
    }

    public PageResult<TaskVO> done(Long userId, String keyword, long pageNum, long pageSize) {
        return engine.pageDone(userId, keyword, pageNum, pageSize);
    }

    public PageResult<InstanceVO> mine(Long userId, String keyword, long pageNum, long pageSize) {
        return engine.pageMine(userId, keyword, pageNum, pageSize);
    }

    public InstanceDetailVO detail(String processInstanceId) {
        if (!StringUtils.hasText(processInstanceId)) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "流程实例 ID 不能为空");
        }
        return engine.detail(processInstanceId);
    }

    /**
     * 催办：发起人提醒当前办理人。
     *
     * <p>未认领的候选任务没有具体办理人，催办无意义，直接拒绝；
     * 会签多人时给每个待办人都发一条，但 30 分钟内只允许催一次。</p>
     */
    public void urge(String processInstanceId, Long userId, String userName) {
        InstanceDetailVO detail = engine.detail(processInstanceId);
        if (!"running".equals(detail.getStatus())) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "流程已结束，不需要催办");
        }
        if (detail.getInitiator() == null || !String.valueOf(userId).equals(detail.getInitiator())) {
            throw new ServiceException(ErrorCode.FORBIDDEN, "只有发起人可以催办");
        }
        List<ActiveTaskVO> tasks = new ArrayList<>();
        for (ActiveTaskVO task : engine.activeTasks(processInstanceId)) {
            if (StringUtils.hasText(task.getAssignee())) {
                tasks.add(task);
            }
        }
        if (tasks.isEmpty()) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "当前任务待认领，催办没有意义");
        }
        LocalDateTime last = messageService.lastUrgeAt(processInstanceId);
        if (last != null && last.isAfter(LocalDateTime.now().minusMinutes(URGE_INTERVAL_MINUTES))) {
            throw new ServiceException(ErrorCode.BAD_REQUEST,
                    "同一流程 " + URGE_INTERVAL_MINUTES + " 分钟内只能催办一次，请稍后再试");
        }

        String name = StringUtils.hasText(detail.getTitle()) ? detail.getTitle() : detail.getProcessName();
        String who = StringUtils.hasText(userName) ? userName : "发起人";
        Set<String> sent = new HashSet<>();
        for (ActiveTaskVO task : tasks) {
            engine.addComment(task.getTaskId(), who + " 催办了该流程");
            if (sent.add(task.getAssignee())) {
                messageService.send(Long.valueOf(task.getAssignee()), WfMessageService.TYPE_URGE,
                        "催办：" + name,
                        task.getProcessName() + " · " + task.getTaskName() + "；" + who + " 提醒尽快处理",
                        processInstanceId);
            }
        }
    }

    public void complete(String taskId, Long userId, String comment) {
        String processInstanceId = processInstanceIdOf(taskId);
        String delegatorName = takeOverIfDelegated(taskId, userId);
        engine.complete(taskId, userId, candidateGroupsOf(userId), withDelegator(comment, delegatorName));
        InstanceDetailVO detail = engine.detail(processInstanceId);
        businessService.afterCompleted(processInstanceId, detail.getStatus(), comment);
        if ("running".equals(detail.getStatus())) {
            notifyActiveTasks(processInstanceId, userId);
        } else {
            notifyInitiator(detail, WfMessageService.TYPE_RESULT, "审批通过", comment);
        }
    }

    public void reject(String taskId, Long userId, String comment) {
        String processInstanceId = processInstanceIdOf(taskId);
        String delegatorName = takeOverIfDelegated(taskId, userId);
        engine.reject(taskId, userId, candidateGroupsOf(userId), withDelegator(comment, delegatorName));
        InstanceDetailVO detail = engine.detail(processInstanceId);
        businessService.afterCompleted(processInstanceId, detail.getStatus(), comment);
        notifyInitiator(detail, WfMessageService.TYPE_RESULT, "审批驳回", comment);
    }

    public void returnToPrevious(String taskId, Long userId, String comment) {
        String processInstanceId = processInstanceIdOf(taskId);
        String delegatorName = takeOverIfDelegated(taskId, userId);
        engine.returnToPrevious(taskId, userId, candidateGroupsOf(userId), withDelegator(comment, delegatorName));
        InstanceDetailVO detail = engine.detail(processInstanceId);
        notifyInitiator(detail, WfMessageService.TYPE_RETURN, "审批退回", comment);
        notifyActiveTasks(processInstanceId, userId);
    }

    public void claim(String taskId, Long userId) {
        engine.claim(taskId, userId, candidateGroupsOf(userId));
    }

    public void withdraw(String processInstanceId, Long userId) {
        engine.withdraw(processInstanceId, userId);
        InstanceDetailVO detail = engine.detail(processInstanceId);
        businessService.afterCompleted(processInstanceId, detail.getStatus(), null);
    }

/** 代理人代办时把意见前缀留出来，历史里能看出是谁签的字 */
    private String withDelegator(String comment, String delegatorName) {
        if (!StringUtils.hasText(delegatorName)) {
            return comment;
        }
        String prefix = "（代 " + delegatorName + " 办理）";
        return StringUtils.hasText(comment) ? prefix + " " + comment : prefix;
    }

    /**
     * 代办前把任务 assignee 改成本人；返回被代人的名字（用于意见前缀）。
     * 不是代理人就抛 403。
     */
    private String takeOverIfDelegated(String taskId, Long userId) {
        String assignee = engine.taskAssignee(taskId);
        if (assignee == null || String.valueOf(userId).equals(assignee)) {
            return null;
        }
        Long owner = Long.valueOf(assignee);
        if (!delegateService.canActAs(userId, owner, engine.taskProcessKey(taskId))) {
            throw new ServiceException(ErrorCode.FORBIDDEN, "只有当前审批人或其代理人可以办理");
        }
        engine.assignTask(taskId, owner, userId);
        return delegateService.displayNameOf(owner);
    }
    /**
     * 新任务到达：只通知“指定人任务”。候选组任务不群发——一个部门几十号人
     * 每人一条，消息就没人看了。
     */
    private void notifyActiveTasks(String processInstanceId, Long skipUserId) {
        for (ActiveTaskVO task : engine.activeTasks(processInstanceId)) {
            if (!StringUtils.hasText(task.getAssignee())) {
                continue;
            }
            Long assignee = Long.valueOf(task.getAssignee());
            if (assignee.equals(skipUserId)) {
                continue;
            }
            String title = StringUtils.hasText(task.getTitle())
                    ? task.getTitle() : task.getProcessName();
            String content = task.getProcessName() + " · " + task.getTaskName()
                    + (StringUtils.hasText(task.getInitiatorName())
                    ? "；发起人 " + task.getInitiatorName() : "");
            messageService.send(assignee, WfMessageService.TYPE_TASK,
                    "待审批：" + title, content, processInstanceId);
        }
    }

    private void notifyInitiator(InstanceDetailVO detail, String type, String label, String comment) {
        if (!StringUtils.hasText(detail.getInitiator())) {
            return;
        }
        Long initiator = Long.valueOf(detail.getInitiator());
        String name = StringUtils.hasText(detail.getTitle())
                ? detail.getTitle() : detail.getProcessName();
        String content = detail.getProcessName() + " · " + label
                + (StringUtils.hasText(comment) ? "，意见：" + comment : "");
        messageService.send(initiator, type, label + "：" + name, content, detail.getProcessInstanceId());
    }

    /** 候选组：没有身份桥时退化为空，只按 assignee 查 */
    private List<String> candidateGroupsOf(Long userId) {
        WorkflowIdentityProvider provider = identityProvider.getIfAvailable();
        return provider == null ? Collections.emptyList() : provider.candidateGroupsOf(userId);
    }

    /** 业务回调需要实例 ID；任务本身在办理后就查不到了，所以先取 */
    private String processInstanceIdOf(String taskId) {
        return engine.processInstanceIdOfTask(taskId);
    }
}