package com.lingxiao.modules.workflow.controller;

import com.lingxiao.common.core.domain.R;
import com.lingxiao.common.log.annotation.Log;
import com.lingxiao.common.log.enums.BusinessType;
import com.lingxiao.common.security.annotation.RequiresPermission;
import com.lingxiao.common.security.util.LoginHelper;
import com.lingxiao.modules.workflow.dto.DelegateRequest;
import com.lingxiao.modules.workflow.dto.DelegateVO;
import com.lingxiao.modules.workflow.service.WfDelegateService;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import javax.validation.Valid;
import java.util.List;

/**
 * 后台工作流 — 委托设置（{@code /api/admin/workflow/delegate/**}）。
 *
 * <p>只能动自己的规则：委托人以 Token 里的用户为准，不接受前端传 delegatorId。</p>
 */
@RestController
@RequestMapping("/api/admin/workflow/delegate")
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfDelegateController {

    private final WfDelegateService delegateService;

    @RequiresPermission("platform:workflow:delegate:list")
    @GetMapping("/list")
    public R<List<DelegateVO>> list() {
        return R.ok(delegateService.listMine(LoginHelper.getUserId()));
    }

    @RequiresPermission("platform:workflow:delegate:add")
    @Log(title = "委托设置", businessType = BusinessType.INSERT)
    @PostMapping
    public R<Long> add(@Valid @RequestBody DelegateRequest request) {
        return R.ok(delegateService.create(request, LoginHelper.getUserId()));
    }

    @RequiresPermission("platform:workflow:delegate:edit")
    @Log(title = "委托设置", businessType = BusinessType.UPDATE)
    @PutMapping("/{delegateId}")
    public R<Void> edit(@PathVariable Long delegateId, @Valid @RequestBody DelegateRequest request) {
        delegateService.update(delegateId, request, LoginHelper.getUserId());
        return R.ok();
    }

    @RequiresPermission("platform:workflow:delegate:status")
    @Log(title = "委托设置", businessType = BusinessType.UPDATE)
    @PutMapping("/{delegateId}/status")
    public R<Void> changeStatus(@PathVariable Long delegateId, @RequestParam String status) {
        delegateService.changeStatus(delegateId, status, LoginHelper.getUserId());
        return R.ok();
    }

    @RequiresPermission("platform:workflow:delegate:remove")
    @Log(title = "委托设置", businessType = BusinessType.DELETE)
    @DeleteMapping("/{delegateId}")
    public R<Void> remove(@PathVariable Long delegateId) {
        delegateService.delete(delegateId, LoginHelper.getUserId());
        return R.ok();
    }
}