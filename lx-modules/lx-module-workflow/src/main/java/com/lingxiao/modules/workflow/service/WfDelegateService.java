package com.lingxiao.modules.workflow.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.lingxiao.common.core.enums.ErrorCode;
import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.dto.DelegateRequest;
import com.lingxiao.modules.workflow.dto.DelegateVO;
import com.lingxiao.modules.workflow.entity.WfDelegate;
import com.lingxiao.modules.workflow.entity.WfProcessDef;
import com.lingxiao.modules.workflow.mapper.WfDelegateMapper;
import com.lingxiao.modules.workflow.mapper.WfProcessDefMapper;
import com.lingxiao.modules.workflow.spi.WorkflowIdentityProvider;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 委托代理：谁在什么时间把审批交给谁。
 *
 * <p>委托不是“把任务踢走”：委托人自己仍能看到，代理人多一个可办入口；
 * 办理时把任务 assignee 改写为代理人，并在意见里留“代 X 办理”。</p>
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfDelegateService {

    private final WfDelegateMapper delegateMapper;

    private final WfProcessDefMapper defMapper;

    private final ObjectProvider<WorkflowIdentityProvider> identityProvider;

    /** 我委托的 + 我代办的 */
    public List<DelegateVO> listMine(Long userId) {
        List<WfDelegate> rules = delegateMapper.selectList(new LambdaQueryWrapper<WfDelegate>()
                .and(w -> w.eq(WfDelegate::getDelegatorId, userId)
                        .or().eq(WfDelegate::getDelegateUserId, userId))
                .orderByDesc(WfDelegate::getCreateTime));
        Map<String, String> processNames = processNames();
        LocalDateTime now = LocalDateTime.now();
        List<DelegateVO> rows = new ArrayList<>();
        for (WfDelegate rule : rules) {
            DelegateVO vo = toVO(rule, processNames, now);
            vo.setRole(rule.getDelegatorId().equals(userId) ? "owner" : "agent");
            rows.add(vo);
        }
        return rows;
    }

    @Transactional(rollbackFor = Exception.class)
    public Long create(DelegateRequest request, Long operatorId) {
        validate(request, operatorId, null);
        WfDelegate rule = new WfDelegate();
        rule.setDelegatorId(operatorId);
        fill(rule, request);
        rule.setCreateBy(operatorId);
        rule.setCreateTime(LocalDateTime.now());
        delegateMapper.insert(rule);
        return rule.getDelegateId();
    }

    @Transactional(rollbackFor = Exception.class)
    public void update(Long delegateId, DelegateRequest request, Long operatorId) {
        WfDelegate rule = mustGetOwn(delegateId, operatorId);
        validate(request, operatorId, delegateId);
        fill(rule, request);
        rule.setUpdateBy(operatorId);
        rule.setUpdateTime(LocalDateTime.now());
        delegateMapper.updateById(rule);
    }

    public void changeStatus(Long delegateId, String status, Long operatorId) {
        if (!"0".equals(status) && !"1".equals(status)) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "状态只能是 0（启用）或 1（停用）");
        }
        WfDelegate rule = mustGetOwn(delegateId, operatorId);
        rule.setStatus(status);
        rule.setUpdateBy(operatorId);
        rule.setUpdateTime(LocalDateTime.now());
        delegateMapper.updateById(rule);
    }

    public void delete(Long delegateId, Long operatorId) {
        mustGetOwn(delegateId, operatorId);
        delegateMapper.deleteById(delegateId);
    }

    /** 代理人在此列规则里可代办；返回去重后的委托人 ID（不限流程，流程在办理时再校验） */
    public List<Long> activeDelegatorIds(Long agentId) {
        LocalDateTime now = LocalDateTime.now();
        return delegateMapper.selectList(new LambdaQueryWrapper<WfDelegate>()
                        .eq(WfDelegate::getDelegateUserId, agentId)
                        .eq(WfDelegate::getStatus, "0")
                        .le(WfDelegate::getStartTime, now)
                        .ge(WfDelegate::getEndTime, now))
                .stream()
                .map(WfDelegate::getDelegatorId)
                .collect(Collectors.toList());
    }

    /**
     * 代理人能否代某委托人办理某个流程：必须存在启用且时间内的规则，
     * 且规则不限流程或与流程 key 匹配。
     */
    public boolean canActAs(Long agentId, Long delegatorId, String processKey) {
        LocalDateTime now = LocalDateTime.now();
        List<WfDelegate> rules = delegateMapper.selectList(new LambdaQueryWrapper<WfDelegate>()
                .eq(WfDelegate::getDelegateUserId, agentId)
                .eq(WfDelegate::getDelegatorId, delegatorId)
                .eq(WfDelegate::getStatus, "0")
                .le(WfDelegate::getStartTime, now)
                .ge(WfDelegate::getEndTime, now));
        for (WfDelegate rule : rules) {
            // 查询条件已过滤，这里再判一次：委托规则是权限判断，宁可保守
            if (!"0".equals(rule.getStatus())) {
                continue;
            }
            if (now.isBefore(rule.getStartTime()) || now.isAfter(rule.getEndTime())) {
                continue;
            }
            if (!StringUtils.hasText(rule.getProcessKey()) || rule.getProcessKey().equals(processKey)) {
                return true;
            }
        }
        return false;
    }

    /** 展示用：代理人代办时显示“代 X” */
    public String displayNameOf(Long userId) {
        WorkflowIdentityProvider provider = identityProvider.getIfAvailable();
        return provider == null || userId == null ? null : provider.displayNameOf(userId);
    }

    private void validate(DelegateRequest request, Long operatorId, Long excludeId) {
        if (request.getDelegateUserId().equals(operatorId)) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "不能把审批委托给自己");
        }
        if (!request.getStartTime().isBefore(request.getEndTime())) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "结束时间必须晚于开始时间");
        }
        // 同一委托人同一时段只允许一条启用规则：时间重叠即拒绝
        List<WfDelegate> overlapped = delegateMapper.selectList(new LambdaQueryWrapper<WfDelegate>()
                .eq(WfDelegate::getDelegatorId, operatorId)
                .eq(WfDelegate::getStatus, "0")
                .lt(WfDelegate::getStartTime, request.getEndTime())
                .gt(WfDelegate::getEndTime, request.getStartTime())
                .ne(excludeId != null, WfDelegate::getDelegateId, excludeId));
        if (!overlapped.isEmpty()) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "这段时间已有生效中的委托，请先停用或调整时间");
        }
        if (StringUtils.hasText(request.getProcessKey())) {
            Long exists = defMapper.selectCount(new LambdaQueryWrapper<WfProcessDef>()
                    .eq(WfProcessDef::getProcessKey, request.getProcessKey())
                    .eq(WfProcessDef::getDelFlag, "0"));
            if (exists == null || exists == 0) {
                throw new ServiceException(ErrorCode.BAD_REQUEST, "流程不存在：" + request.getProcessKey());
            }
        }
    }

    private void fill(WfDelegate rule, DelegateRequest request) {
        rule.setDelegateUserId(request.getDelegateUserId());
        rule.setStartTime(request.getStartTime());
        rule.setEndTime(request.getEndTime());
        rule.setProcessKey(StringUtils.hasText(request.getProcessKey()) ? request.getProcessKey() : null);
        rule.setRemark(request.getRemark());
        if (!StringUtils.hasText(rule.getStatus())) {
            rule.setStatus("0");
        }
    }

    private WfDelegate mustGetOwn(Long delegateId, Long operatorId) {
        WfDelegate rule = delegateMapper.selectById(delegateId);
        if (rule == null) {
            throw new ServiceException(ErrorCode.NOT_FOUND, "委托规则不存在");
        }
        if (!rule.getDelegatorId().equals(operatorId)) {
            throw new ServiceException(ErrorCode.FORBIDDEN, "只能修改自己的委托");
        }
        return rule;
    }

    private Map<String, String> processNames() {
        return defMapper.selectList(new LambdaQueryWrapper<WfProcessDef>()
                        .eq(WfProcessDef::getDelFlag, "0"))
                .stream()
                .collect(Collectors.toMap(WfProcessDef::getProcessKey, WfProcessDef::getName,
                        (a, b) -> a, LinkedHashMap::new));
    }

    private DelegateVO toVO(WfDelegate rule, Map<String, String> processNames, LocalDateTime now) {
        DelegateVO vo = new DelegateVO();
        vo.setDelegateId(rule.getDelegateId());
        vo.setDelegatorId(rule.getDelegatorId());
        vo.setDelegatorName(displayNameOf(rule.getDelegatorId()));
        vo.setDelegateUserId(rule.getDelegateUserId());
        vo.setDelegateUserName(displayNameOf(rule.getDelegateUserId()));
        vo.setStartTime(rule.getStartTime());
        vo.setEndTime(rule.getEndTime());
        vo.setProcessKey(rule.getProcessKey());
        vo.setProcessName(StringUtils.hasText(rule.getProcessKey())
                ? processNames.get(rule.getProcessKey()) : null);
        vo.setStatus(rule.getStatus());
        vo.setRemark(rule.getRemark());
        vo.setActive("0".equals(rule.getStatus())
                && !now.isBefore(rule.getStartTime()) && !now.isAfter(rule.getEndTime()));
        return vo;
    }
}