package com.lingxiao.modules.workflow.controller;

import com.lingxiao.common.core.domain.R;
import com.lingxiao.common.security.annotation.RequiresPermission;
import com.lingxiao.modules.workflow.dto.WorkflowUserVO;
import com.lingxiao.modules.workflow.spi.WorkflowIdentityProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Collections;
import java.util.List;

/**
 * 工作流身份选项（{@code /api/admin/workflow/identity/**}）。
 *
 * <p>发起页需要选审批人，但普通员工没有系统用户列表权限；这里用
 * {@code instance:start} 作为门禁，只回 id / 账号 / 昵称 / 部门名，不暴露其他用户字段。</p>
 *
 * <p>实现由组合根的身份桥提供；桥不存在时返回空列表，不让发起页崩掉。</p>
 */
@RestController
@RequestMapping("/api/admin/workflow/identity")
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfIdentityController {

    private final ObjectProvider<WorkflowIdentityProvider> identityProvider;

    @RequiresPermission("platform:workflow:instance:start")
    @GetMapping("/users")
    public R<List<WorkflowUserVO>> users(@RequestParam(required = false) String keyword,
                                         @RequestParam(defaultValue = "20") int limit) {
        WorkflowIdentityProvider provider = identityProvider.getIfAvailable();
        if (provider == null) {
            return R.ok(Collections.emptyList());
        }
        return R.ok(provider.searchUsers(keyword, limit));
    }
}