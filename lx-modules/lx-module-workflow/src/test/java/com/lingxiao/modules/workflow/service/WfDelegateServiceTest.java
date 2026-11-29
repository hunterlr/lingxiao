package com.lingxiao.modules.workflow.service;

import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.dto.DelegateRequest;
import com.lingxiao.modules.workflow.entity.WfDelegate;
import com.lingxiao.modules.workflow.mapper.WfDelegateMapper;
import com.lingxiao.modules.workflow.mapper.WfProcessDefMapper;
import com.lingxiao.modules.workflow.spi.WorkflowIdentityProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;

import java.time.LocalDateTime;
import java.util.Collections;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * 委托规则校验：不能委托给自己、时间不能倒挂、时段不能重叠、流程范围生效。
 */
class WfDelegateServiceTest {

    private WfDelegateMapper delegateMapper;

    private WfDelegateService service;

    @BeforeEach
    void setUp() {
        delegateMapper = mock(WfDelegateMapper.class);
        @SuppressWarnings("unchecked")
        ObjectProvider<WorkflowIdentityProvider> provider = mock(ObjectProvider.class);
        service = new WfDelegateService(delegateMapper, mock(WfProcessDefMapper.class), provider);
    }

    private DelegateRequest request(LocalDateTime start, LocalDateTime end, String processKey) {
        DelegateRequest request = new DelegateRequest();
        request.setDelegateUserId(2L);
        request.setStartTime(start);
        request.setEndTime(end);
        request.setProcessKey(processKey);
        return request;
    }

    @Test
    void rejectsDelegateToSelf() {
        LocalDateTime now = LocalDateTime.now();
        DelegateRequest request = request(now, now.plusDays(1), null);
        request.setDelegateUserId(1L);

        ServiceException e = assertThrows(ServiceException.class, () -> service.create(request, 1L));

        assertTrue(e.getMessage().contains("自己"));
    }

    @Test
    void rejectsEndBeforeStart() {
        LocalDateTime now = LocalDateTime.now();

        ServiceException e = assertThrows(ServiceException.class,
                () -> service.create(request(now, now.minusHours(1), null), 1L));

        assertTrue(e.getMessage().contains("结束时间"));
    }

    @Test
    void rejectsOverlappedPeriod() {
        LocalDateTime now = LocalDateTime.now();
        WfDelegate existing = new WfDelegate();
        existing.setDelegateId(9L);
        when(delegateMapper.selectList(any())).thenReturn(Collections.singletonList(existing));

        ServiceException e = assertThrows(ServiceException.class,
                () -> service.create(request(now, now.plusDays(1), null), 1L));

        assertTrue(e.getMessage().contains("已有生效中的委托"));
    }

    @Test
    void canActAsRespectsProcessScope() {
        LocalDateTime now = LocalDateTime.now();
        WfDelegate scoped = new WfDelegate();
        scoped.setDelegatorId(1L);
        scoped.setDelegateUserId(2L);
        scoped.setStartTime(now.minusHours(1));
        scoped.setEndTime(now.plusHours(1));
        scoped.setStatus("0");
        scoped.setProcessKey("demo_leave");
        when(delegateMapper.selectList(any())).thenReturn(Collections.singletonList(scoped));

        assertTrue(service.canActAs(2L, 1L, "demo_leave"));
        assertFalse(service.canActAs(2L, 1L, "demo_amount"));
    }

    @Test
    void canActAsRequiresEnabledRule() {
        LocalDateTime now = LocalDateTime.now();
        WfDelegate disabled = new WfDelegate();
        disabled.setStartTime(now.minusHours(1));
        disabled.setEndTime(now.plusHours(1));
        disabled.setStatus("1");
        when(delegateMapper.selectList(any())).thenReturn(Collections.singletonList(disabled));

        assertFalse(service.canActAs(2L, 1L, "demo_leave"));
        assertNotNull(now);
    }
}