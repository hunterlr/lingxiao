package com.lingxiao.modules.workflow.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.lingxiao.common.core.enums.ErrorCode;
import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.dto.InstanceDetailVO;
import com.lingxiao.modules.workflow.dto.StartBusinessRequest;
import com.lingxiao.modules.workflow.dto.StartProcessCmd;
import com.lingxiao.modules.workflow.entity.WfBusiness;
import com.lingxiao.modules.workflow.entity.WfProcessDef;
import com.lingxiao.modules.workflow.mapper.WfBusinessMapper;
import com.lingxiao.modules.workflow.spi.WorkflowBusinessHandler;
import com.lingxiao.modules.workflow.spi.WorkflowEngine;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 业务单据审批：发起 + 结束回调 + 判重。
 *
 * <p>业务模块（CMS 文章审核）只调这里，不碰引擎；回调实现由业务模块提供，
 * 通过 {@link WorkflowBusinessHandler#businessType()} 匹配。</p>
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfBusinessService {

    private final WfBusinessMapper businessMapper;

    private final WfProcessService processService;

    private final WorkflowEngine engine;

    /** 业务回调实现；没有任何业务接入时为空列表 */
    private final List<WorkflowBusinessHandler> handlers;

    /**
     * 为业务单据发起审批；同一单据已在审批中则拒绝（唯一键 + 显式判断双保险）。
     */
    @Transactional(rollbackFor = Exception.class)
    public String start(StartBusinessRequest request, Long userId, String userName) {
        WfBusiness running = findByBusiness(request.getBusinessType(), request.getBusinessId());
        if (running != null && "running".equals(running.getStatus())) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "该单据已在审批中");
        }
        WfProcessDef def = processService.mustGetActive(request.getProcessKey());

        Map<String, Object> variables = new LinkedHashMap<>(request.getVariables());
        variables.put("title", request.getTitle());
        variables.put("initiator", userId);
        variables.put("initiatorName", userName);
        variables.put("assigneeNames", request.getAssigneeNames());

        StartProcessCmd cmd = new StartProcessCmd();
        cmd.setProcessKey(def.getProcessKey());
        cmd.setBusinessKey(request.getBusinessType() + ":" + request.getBusinessId());
        cmd.setUserId(userId);
        cmd.setTitle(request.getTitle());
        cmd.setVariables(variables);
        String processInstanceId = engine.start(cmd);

        WfBusiness business = running == null ? new WfBusiness() : running;
        business.setBusinessType(request.getBusinessType());
        business.setBusinessId(request.getBusinessId());
        business.setProcessKey(def.getProcessKey());
        business.setProcessInstanceId(processInstanceId);
        business.setStatus("running");
        business.setTitle(request.getTitle());
        if (business.getId() == null) {
            business.setCreateBy(userId);
            business.setCreateTime(LocalDateTime.now());
            businessMapper.insert(business);
        } else {
            business.setUpdateTime(LocalDateTime.now());
            businessMapper.updateById(business);
        }

        handlerOf(request.getBusinessType())
                .ifPresent(handler -> handler.onStarted(String.valueOf(request.getBusinessId()), processInstanceId));
        return processInstanceId;
    }

    /**
     * 任务办理 / 撤回后调用：实例结束才回调业务，终态判重。
     *
     * <p>由 {@code WfRuntimeService} 在同一个事务里调用，回调抛异常会连带任务回滚。</p>
     */
    public void afterCompleted(String processInstanceId, String comment) {
        WfBusiness business = businessMapper.selectOne(new LambdaQueryWrapper<WfBusiness>()
                .eq(WfBusiness::getProcessInstanceId, processInstanceId));
        if (business == null || !"running".equals(business.getStatus())) {
            return;
        }
        InstanceDetailVO detail = engine.detail(processInstanceId);
        String status = detail.getStatus();
        if ("running".equals(status)) {
            return;
        }
        business.setStatus(status);
        business.setUpdateTime(LocalDateTime.now());
        businessMapper.updateById(business);

        String businessId = String.valueOf(business.getBusinessId());
        WorkflowBusinessHandler handler = handlerOf(business.getBusinessType()).orElse(null);
        if (handler == null) {
            log.warn("没有业务回调实现，跳过：{}", business.getBusinessType());
            return;
        }
        if ("completed".equals(status)) {
            handler.onFinished(businessId, "approved", comment);
        } else if ("rejected".equals(status)) {
            handler.onFinished(businessId, "rejected", comment);
        } else {
            handler.onCanceled(businessId, comment);
        }
    }

    public WfBusiness findByBusiness(String businessType, Long businessId) {
        return businessMapper.selectOne(new LambdaQueryWrapper<WfBusiness>()
                .eq(WfBusiness::getBusinessType, businessType)
                .eq(WfBusiness::getBusinessId, businessId));
    }

    private java.util.Optional<WorkflowBusinessHandler> handlerOf(String businessType) {
        return handlers.stream()
                .filter(handler -> handler.businessType().equals(businessType))
                .findFirst();
    }
}