package com.lingxiao.modules.workflow.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.lingxiao.common.core.domain.PageResult;
import com.lingxiao.common.core.enums.ErrorCode;
import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.entity.WfMessage;
import com.lingxiao.modules.workflow.mapper.WfMessageMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;

/**
 * 站内信：写入与读取。
 *
 * <p>消息只服务“指定人任务”：候选组任务群发会打扰整个部门，靠待办列表即可。
 * 读取一律按当前登录人过滤，不接受前端传 userId。</p>
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfMessageService {

    public static final String TYPE_TASK = "task";

    public static final String TYPE_RESULT = "result";

    public static final String TYPE_RETURN = "return";

    public static final String TYPE_URGE = "urge";

    private static final String BIZ_INSTANCE = "instance";

    private final WfMessageMapper messageMapper;

    /**
     * 写一条消息；userId 为空直接跳过（匿名或系统动作不通知）。
     */
    public void send(Long userId, String type, String title, String content, String processInstanceId) {
        if (userId == null || !StringUtils.hasText(title)) {
            return;
        }
        WfMessage message = new WfMessage();
        message.setUserId(userId);
        message.setMsgType(type);
        message.setTitle(truncate(title, 128));
        message.setContent(truncate(content == null ? "" : content, 500));
        message.setBizType(BIZ_INSTANCE);
        message.setBizId(processInstanceId);
        message.setReadFlag("0");
        message.setCreateTime(LocalDateTime.now());
        messageMapper.insert(message);
    }

    public PageResult<WfMessage> page(Long userId, boolean unreadOnly, long pageNum, long pageSize) {
        Page<WfMessage> page = new Page<>(Math.max(pageNum, 1), Math.min(Math.max(pageSize, 1), 100));
        LambdaQueryWrapper<WfMessage> wrapper = new LambdaQueryWrapper<WfMessage>()
                .eq(WfMessage::getUserId, userId)
                .eq(unreadOnly, WfMessage::getReadFlag, "0")
                .orderByDesc(WfMessage::getCreateTime);
        Page<WfMessage> result = messageMapper.selectPage(page, wrapper);
        return PageResult.of(result.getTotal(), result.getCurrent(), result.getSize(), result.getRecords());
    }

    public long unreadCount(Long userId) {
        Long count = messageMapper.selectCount(new LambdaQueryWrapper<WfMessage>()
                .eq(WfMessage::getUserId, userId)
                .eq(WfMessage::getReadFlag, "0"));
        return count == null ? 0 : count;
    }

    public void markRead(Long msgId, Long userId) {
        WfMessage message = messageMapper.selectById(msgId);
        if (message == null || !userId.equals(message.getUserId())) {
            throw new ServiceException(ErrorCode.NOT_FOUND, "消息不存在");
        }
        if ("1".equals(message.getReadFlag())) {
            return;
        }
        messageMapper.update(null, new LambdaUpdateWrapper<WfMessage>()
                .eq(WfMessage::getMsgId, msgId)
                .set(WfMessage::getReadFlag, "1")
                .set(WfMessage::getReadTime, LocalDateTime.now()));
    }

    public void markAllRead(Long userId) {
        messageMapper.update(null, new LambdaUpdateWrapper<WfMessage>()
                .eq(WfMessage::getUserId, userId)
                .eq(WfMessage::getReadFlag, "0")
                .set(WfMessage::getReadFlag, "1")
                .set(WfMessage::getReadTime, LocalDateTime.now()));
    }

    /** 某实例最近一次催办时间；没有催办过返回 null（限频用） */
    public LocalDateTime lastUrgeAt(String processInstanceId) {
        Page<WfMessage> page = new Page<>(1, 1);
        Page<WfMessage> result = messageMapper.selectPage(page, new LambdaQueryWrapper<WfMessage>()
                .eq(WfMessage::getBizType, BIZ_INSTANCE)
                .eq(WfMessage::getBizId, processInstanceId)
                .eq(WfMessage::getMsgType, TYPE_URGE)
                .orderByDesc(WfMessage::getCreateTime));
        return result.getRecords().isEmpty() ? null : result.getRecords().get(0).getCreateTime();
    }

    private String truncate(String text, int max) {
        return text.length() <= max ? text : text.substring(0, max);
    }
}