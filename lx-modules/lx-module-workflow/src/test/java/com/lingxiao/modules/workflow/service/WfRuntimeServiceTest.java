package com.lingxiao.modules.workflow.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.dto.FormField;
import com.lingxiao.modules.workflow.dto.FormSchema;
import com.lingxiao.modules.workflow.dto.StartProcessCmd;
import com.lingxiao.modules.workflow.dto.StartProcessRequest;
import com.lingxiao.modules.workflow.entity.WfForm;
import com.lingxiao.modules.workflow.entity.WfProcessDef;
import com.lingxiao.common.core.domain.PageResult;
import com.lingxiao.modules.workflow.dto.ActiveTaskVO;
import com.lingxiao.modules.workflow.dto.InstanceDetailVO;
import com.lingxiao.modules.workflow.dto.TaskVO;
import com.lingxiao.modules.workflow.spi.WorkflowEngine;
import com.lingxiao.modules.workflow.spi.WorkflowIdentityProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.util.Arrays;
import java.util.Collections;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 发起流程：表单校验、系统变量、实例快照。
 */
class WfRuntimeServiceTest {

    private WfProcessService processService;

    private WfFormService formService;

    private WorkflowEngine engine;

    private WfRuntimeService service;

    @BeforeEach
    void setUp() {
        processService = mock(WfProcessService.class);
        formService = mock(WfFormService.class);
        engine = mock(WorkflowEngine.class);
        when(engine.activeTasks(anyString())).thenReturn(Collections.emptyList());
        service = new WfRuntimeService(processService, formService,
                new WfFormValidator(new ObjectMapper()), engine, mock(WfBusinessService.class),
                mock(WfMessageService.class), mock(WfDelegateService.class),
                mock(org.springframework.beans.factory.ObjectProvider.class));
    }

    private WfProcessDef def(String formKey) {
        WfProcessDef def = new WfProcessDef();
        def.setProcessKey("demo_leave");
        def.setFormKey(formKey);
        return def;
    }

    private StartProcessRequest request(Map<String, Object> formData) {
        StartProcessRequest request = new StartProcessRequest();
        request.setProcessKey("demo_leave");
        request.setTitle("请假申请");
        request.setRemark("事假一天");
        request.setFormData(formData);
        request.setAssigneeNames(Collections.singletonMap("10", "张三"));
        return request;
    }

    private WorkflowIdentityProvider provider(String... groups) {
        WorkflowIdentityProvider provider = mock(WorkflowIdentityProvider.class);
        when(provider.candidateGroupsOf(1L)).thenReturn(Arrays.asList(groups));
        return provider;
    }

    private WfRuntimeService withProvider(WorkflowIdentityProvider provider) {
        @SuppressWarnings("unchecked")
        org.springframework.beans.factory.ObjectProvider<WorkflowIdentityProvider> objectProvider =
                mock(org.springframework.beans.factory.ObjectProvider.class);
        when(objectProvider.getIfAvailable()).thenReturn(provider);
        return new WfRuntimeService(processService, formService,
                new WfFormValidator(new ObjectMapper()), engine, mock(WfBusinessService.class),
                mock(WfMessageService.class), mock(WfDelegateService.class),
                objectProvider);
    }

    private WfRuntimeService withMessages(WfMessageService messages) {
        @SuppressWarnings("unchecked")
        org.springframework.beans.factory.ObjectProvider<WorkflowIdentityProvider> objectProvider =
                mock(org.springframework.beans.factory.ObjectProvider.class);
        return new WfRuntimeService(processService, formService,
                new WfFormValidator(new ObjectMapper()), engine, mock(WfBusinessService.class),
                messages, mock(WfDelegateService.class), objectProvider);
    }

    private InstanceDetailVO runningDetail(String initiator) {
        InstanceDetailVO detail = new InstanceDetailVO();
        detail.setProcessInstanceId("pi-1");
        detail.setStatus("running");
        detail.setTitle("请假申请");
        detail.setProcessName("示例：两级审批");
        detail.setInitiator(initiator);
        return detail;
    }

    private ActiveTaskVO assignedTask(String assignee) {
        ActiveTaskVO task = new ActiveTaskVO();
        task.setTaskId("t1");
        task.setTaskName("一级审批");
        task.setAssignee(assignee);
        task.setTitle("请假申请");
        task.setProcessName("示例：两级审批");
        return task;
    }

    @Test
    void urgeRejectsNonInitiator() {
        WfMessageService messages = mock(WfMessageService.class);
        WfRuntimeService runtime = withMessages(messages);
        when(engine.detail("pi-1")).thenReturn(runningDetail("2"));

        ServiceException e = assertThrows(ServiceException.class, () -> runtime.urge("pi-1", 1L, "管理员"));

        assertTrue(e.getMessage().contains("发起人"));
        verify(messages, never()).send(any(), anyString(), anyString(), anyString(), anyString());
    }

    @Test
    void urgeRejectsUnclaimedCandidateTask() {
        WfMessageService messages = mock(WfMessageService.class);
        WfRuntimeService runtime = withMessages(messages);
        when(engine.detail("pi-1")).thenReturn(runningDetail("1"));
        when(engine.activeTasks("pi-1")).thenReturn(Collections.singletonList(assignedTask(null)));

        ServiceException e = assertThrows(ServiceException.class, () -> runtime.urge("pi-1", 1L, "管理员"));

        assertTrue(e.getMessage().contains("待认领"));
    }

    @Test
    void urgeSendsMessageAndComment() {
        WfMessageService messages = mock(WfMessageService.class);
        WfRuntimeService runtime = withMessages(messages);
        when(engine.detail("pi-1")).thenReturn(runningDetail("1"));
        when(engine.activeTasks("pi-1")).thenReturn(Collections.singletonList(assignedTask("2")));
        when(messages.lastUrgeAt("pi-1")).thenReturn(null);

        runtime.urge("pi-1", 1L, "管理员");

        verify(messages).send(eq(2L), eq(WfMessageService.TYPE_URGE), anyString(), anyString(), eq("pi-1"));
        verify(engine).addComment(eq("t1"), anyString());
    }

    @Test
    void urgeRespectsThirtyMinuteWindow() {
        WfMessageService messages = mock(WfMessageService.class);
        WfRuntimeService runtime = withMessages(messages);
        when(engine.detail("pi-1")).thenReturn(runningDetail("1"));
        when(engine.activeTasks("pi-1")).thenReturn(Collections.singletonList(assignedTask("2")));
        when(messages.lastUrgeAt("pi-1")).thenReturn(java.time.LocalDateTime.now().minusMinutes(5));

        ServiceException e = assertThrows(ServiceException.class, () -> runtime.urge("pi-1", 1L, "管理员"));

        assertTrue(e.getMessage().contains("30 分钟"));
        verify(messages, never()).send(any(), anyString(), anyString(), anyString(), anyString());
    }

    @Test
    void completeNotifiesNextAssignee() {
        WfMessageService messages = mock(WfMessageService.class);
        @SuppressWarnings("unchecked")
        org.springframework.beans.factory.ObjectProvider<WorkflowIdentityProvider> objectProvider =
                mock(org.springframework.beans.factory.ObjectProvider.class);
        WfRuntimeService runtime = new WfRuntimeService(processService, formService,
                new WfFormValidator(new ObjectMapper()), engine, mock(WfBusinessService.class),
                messages, mock(WfDelegateService.class), objectProvider);

        when(engine.processInstanceIdOfTask("t1")).thenReturn("pi-1");
        InstanceDetailVO detail = new InstanceDetailVO();
        detail.setProcessInstanceId("pi-1");
        detail.setStatus("running");
        detail.setTitle("请假申请");
        detail.setProcessName("示例：两级审批");
        detail.setInitiator("1");
        when(engine.detail("pi-1")).thenReturn(detail);
        ActiveTaskVO next = new ActiveTaskVO();
        next.setTaskId("t2");
        next.setTaskName("二级审批");
        next.setAssignee("2");
        next.setTitle("请假申请");
        next.setProcessName("示例：两级审批");
        next.setInitiatorName("管理员");
        when(engine.activeTasks("pi-1")).thenReturn(Collections.singletonList(next));

        runtime.complete("t1", 1L, "一级同意");

        verify(messages).send(eq(2L), eq(WfMessageService.TYPE_TASK), anyString(), anyString(), eq("pi-1"));
    }

    @Test
    void completeFinalNotifiesInitiator() {
        WfMessageService messages = mock(WfMessageService.class);
        @SuppressWarnings("unchecked")
        org.springframework.beans.factory.ObjectProvider<WorkflowIdentityProvider> objectProvider =
                mock(org.springframework.beans.factory.ObjectProvider.class);
        WfRuntimeService runtime = new WfRuntimeService(processService, formService,
                new WfFormValidator(new ObjectMapper()), engine, mock(WfBusinessService.class),
                messages, mock(WfDelegateService.class), objectProvider);

        when(engine.processInstanceIdOfTask("t1")).thenReturn("pi-1");
        InstanceDetailVO detail = new InstanceDetailVO();
        detail.setProcessInstanceId("pi-1");
        detail.setStatus("completed");
        detail.setTitle("请假申请");
        detail.setProcessName("示例：两级审批");
        detail.setInitiator("1");
        when(engine.detail("pi-1")).thenReturn(detail);

        runtime.complete("t1", 2L, "二级同意");

        verify(messages).send(eq(1L), eq(WfMessageService.TYPE_RESULT), anyString(), anyString(), eq("pi-1"));
    }

    @Test
    void claimPassesCandidateGroupsToEngine() {
        WfRuntimeService withGroups = withProvider(provider("role:1", "dept:5"));

        withGroups.claim("t1", 1L);

        verify(engine).claim("t1", 1L, Arrays.asList("role:1", "dept:5"));
    }

    @Test
    void todoFillsCandidateLabels() {
        WorkflowIdentityProvider provider = provider("dept:5");
        when(provider.describeGroup("dept:5")).thenReturn("部门「研发部」");
        WfRuntimeService withGroups = withProvider(provider);

        TaskVO row = new TaskVO();
        row.setTaskId("t1");
        row.setClaimed(false);
        row.setCandidateGroups(Collections.singletonList("dept:5"));
        when(engine.pageTodo(1L, Arrays.asList("dept:5"), null, 1, 10))
                .thenReturn(com.lingxiao.common.core.domain.PageResult.of(1, 1, 10, Collections.singletonList(row)));

        PageResult<TaskVO> result = withGroups.todo(1L, null, 1, 10);

        assertEquals("部门「研发部」", result.getRecords().get(0).getCandidateLabels().get(0));
    }

    @Test
    void startWithoutFormRejectsFormData() {
        when(processService.mustGetActive("demo_leave")).thenReturn(def(null));
        when(formService.mustPublished(null)).thenReturn(null);

        ServiceException e = assertThrows(ServiceException.class,
                () -> service.start(request(Collections.singletonMap("reason", "x")), 1L, "管理员"));

        assertTrue(e.getMessage().contains("没有绑定表单"));
        verify(engine, never()).start(any());
    }

    @Test
    void startWritesValidatedFormDataAndSnapshot() {
        WfForm form = new WfForm();
        form.setFormKey("demo_leave_form");
        form.setName("请假申请");
        form.setVersion(2);
        when(processService.mustGetActive("demo_leave")).thenReturn(def("demo_leave_form"));
        when(formService.mustPublished("demo_leave_form")).thenReturn(form);

        FormSchema schema = new FormSchema();
        FormField reason = new FormField();
        reason.setKey("reason");
        reason.setLabel("事由");
        reason.setType(WfFormValidator.TYPE_TEXTAREA);
        reason.setRequired(true);
        schema.setFields(Collections.singletonList(reason));
        when(formService.schemaOf(form, 2)).thenReturn(schema);
        when(engine.start(any())).thenReturn("pi-1");
        when(formService.toJson(any())).thenReturn("{\"reason\":\"家中有事\"}");

        Map<String, Object> formData = new HashMap<>();
        formData.put("reason", " 家中有事 ");
        String id = service.start(request(formData), 1L, "管理员");

        assertEquals("pi-1", id);
        ArgumentCaptor<StartProcessCmd> captor = ArgumentCaptor.forClass(StartProcessCmd.class);
        verify(engine).start(captor.capture());
        StartProcessCmd cmd = captor.getValue();
        assertEquals("家中有事", cmd.getVariables().get("reason"));
        assertEquals("请假申请", cmd.getVariables().get("title"));
        assertEquals(1L, cmd.getVariables().get("initiator"));
        assertEquals("管理员", cmd.getVariables().get("initiatorName"));
        assertTrue(cmd.getBusinessKey().startsWith("manual:"));
        verify(formService).saveInstanceForm(eq("pi-1"), eq(form), eq(2), anyString());
    }

    @Test
    void startRejectsMissingRequiredField() {
        WfForm form = new WfForm();
        form.setFormKey("demo_leave_form");
        form.setVersion(1);
        when(processService.mustGetActive("demo_leave")).thenReturn(def("demo_leave_form"));
        when(formService.mustPublished("demo_leave_form")).thenReturn(form);

        FormSchema schema = new FormSchema();
        FormField approver = new FormField();
        approver.setKey("approver");
        approver.setLabel("一级审批人");
        approver.setType(WfFormValidator.TYPE_USER);
        approver.setRequired(true);
        schema.setFields(Arrays.asList(approver));
        when(formService.schemaOf(form, 1)).thenReturn(schema);

        ServiceException e = assertThrows(ServiceException.class,
                () -> service.start(request(new HashMap<>()), 1L, "管理员"));

        assertTrue(e.getMessage().contains("一级审批人"));
        verify(engine, never()).start(any());
        verify(formService, never()).saveInstanceForm(anyString(), any(), any(), anyString());
    }
}