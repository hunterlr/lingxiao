package com.lingxiao.modules.workflow.service;

import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.entity.WfMessage;
import com.lingxiao.modules.workflow.mapper.WfMessageMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 站内信：写入默认值、越权读取、陌生人消息拒绝。
 */
class WfMessageServiceTest {

    private WfMessageMapper messageMapper;

    private WfMessageService service;

    @BeforeEach
    void setUp() {
        messageMapper = mock(WfMessageMapper.class);
        service = new WfMessageService(messageMapper);
    }

    @Test
    void sendSkipsAnonymousRecipient() {
        service.send(null, WfMessageService.TYPE_TASK, "待审批", "内容", "pi-1");

        verify(messageMapper, never()).insert(any());
    }

    @Test
    void sendFillsUnreadFlagAndBiz() {
        service.send(1L, WfMessageService.TYPE_TASK, "待审批：请假", "示例流程 · 一级审批", "pi-9");

        ArgumentCaptor<WfMessage> captor = ArgumentCaptor.forClass(WfMessage.class);
        verify(messageMapper).insert(captor.capture());
        WfMessage message = captor.getValue();
        assertEquals(1L, message.getUserId());
        assertEquals("0", message.getReadFlag());
        assertEquals("instance", message.getBizType());
        assertEquals("pi-9", message.getBizId());
        assertNotNull(message.getCreateTime());
    }

    @Test
    void markReadRejectsOtherUsersMessage() {
        WfMessage message = new WfMessage();
        message.setMsgId(5L);
        message.setUserId(2L);
        message.setReadFlag("0");
        when(messageMapper.selectById(5L)).thenReturn(message);

        ServiceException e = assertThrows(ServiceException.class, () -> service.markRead(5L, 1L));

        assertNotNull(e.getMessage());
        verify(messageMapper, never()).update(any(), any());
    }
}