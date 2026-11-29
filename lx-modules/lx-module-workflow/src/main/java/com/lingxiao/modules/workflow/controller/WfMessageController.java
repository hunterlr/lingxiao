package com.lingxiao.modules.workflow.controller;

import com.lingxiao.common.core.domain.PageResult;
import com.lingxiao.common.core.domain.R;
import com.lingxiao.common.log.annotation.Log;
import com.lingxiao.common.log.enums.BusinessType;
import com.lingxiao.common.security.util.LoginHelper;
import com.lingxiao.modules.workflow.entity.WfMessage;
import com.lingxiao.modules.workflow.service.WfMessageService;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 后台工作流 — 站内信（{@code /api/admin/workflow/message/**}）。
 *
 * <p>只读自己的消息，不传 userId；任何登录用户都能看自己的铃铛，
 * 所以不加权限码，只受模块开关控制。</p>
 */
@RestController
@RequestMapping("/api/admin/workflow/message")
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfMessageController {

    private final WfMessageService messageService;

    @GetMapping("/list")
    public R<PageResult<WfMessage>> list(@RequestParam(defaultValue = "1") long pageNum,
                                         @RequestParam(defaultValue = "10") long pageSize,
                                         @RequestParam(defaultValue = "false") boolean unreadOnly) {
        return R.ok(messageService.page(LoginHelper.getUserId(), unreadOnly, pageNum, pageSize));
    }

    @GetMapping("/unread-count")
    public R<Long> unreadCount() {
        return R.ok(messageService.unreadCount(LoginHelper.getUserId()));
    }

    @PostMapping("/{msgId}/read")
    @Log(title = "站内信", businessType = BusinessType.UPDATE)
    public R<Void> markRead(@PathVariable Long msgId) {
        messageService.markRead(msgId, LoginHelper.getUserId());
        return R.ok();
    }

    @PostMapping("/read-all")
    @Log(title = "站内信", businessType = BusinessType.UPDATE)
    public R<Void> markAllRead() {
        messageService.markAllRead(LoginHelper.getUserId());
        return R.ok();
    }
}