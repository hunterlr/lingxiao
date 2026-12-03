package com.lingxiao.modules.workflow.controller;

import com.lingxiao.common.core.domain.R;
import com.lingxiao.common.log.annotation.Log;
import com.lingxiao.common.log.enums.BusinessType;
import com.lingxiao.common.security.annotation.RequiresPermission;
import com.lingxiao.common.security.util.LoginHelper;
import com.lingxiao.modules.workflow.dto.ProcessDefVO;
import com.lingxiao.modules.workflow.dto.SimpleModel;
import com.lingxiao.modules.workflow.service.WfSimpleModelService;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 简易审批流设计器接口（{@code /api/admin/workflow/process/simple*}）。
 */
@RestController
@RequestMapping("/api/admin/workflow/process")
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WfSimpleModelController {

    private final WfSimpleModelService simpleModelService;

    /** 保存简易模型：后端转 BPMN 并部署，返回新的流程版本。 */
    @RequiresPermission("platform:workflow:process:import")
    @Log(title = "简易流程", businessType = BusinessType.INSERT)
    @PostMapping("/simple")
    public R<ProcessDefVO> save(@RequestBody SimpleModel model) {
        return R.ok(simpleModelService.save(model, LoginHelper.getUserId()));
    }

    /** 简易设计器回显；专业模式创建的流程返回 400。 */
    @RequiresPermission("platform:workflow:process:list")
    @GetMapping("/{defId}/simple-model")
    public R<SimpleModel> detail(@PathVariable Long defId) {
        return R.ok(simpleModelService.detail(defId));
    }
}