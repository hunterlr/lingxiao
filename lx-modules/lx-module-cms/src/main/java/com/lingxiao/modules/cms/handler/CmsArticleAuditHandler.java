package com.lingxiao.modules.cms.handler;

import com.lingxiao.modules.cms.entity.CmsArticle;
import com.lingxiao.modules.cms.mapper.CmsArticleMapper;
import com.lingxiao.modules.cms.service.CmsArticleService;
import com.lingxiao.modules.workflow.spi.WorkflowBusinessHandler;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * 文章审核的业务回调：流程结束 / 撤回时改文章状态。
 *
 * <p>工作流模块只认 {@code cms_article} 这个类型；本类在工作流关闭时也会装配，
 * 但没有流程可跑，所以不会被调用。</p>
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "lx.module.modules.cms.enabled", havingValue = "true")
public class CmsArticleAuditHandler implements WorkflowBusinessHandler {

    private final CmsArticleService articleService;

    private final CmsArticleMapper articleMapper;

    @Override
    public String businessType() {
        return CmsArticleService.AUDIT_BUSINESS_TYPE;
    }

    @Override
    public String titleOf(String businessId) {
        CmsArticle article = articleMapper.selectById(Long.valueOf(businessId));
        return article == null ? null : article.getTitle();
    }

    @Override
    public void onStarted(String businessId, String processInstanceId) {
        log.info("文章 {} 进入审核，流程实例 {}", businessId, processInstanceId);
    }

    @Override
    public void onFinished(String businessId, String result, String comment) {
        Long articleId = Long.valueOf(businessId);
        if ("approved".equals(result)) {
            articleService.approveAudit(articleId, comment);
        } else {
            articleService.rejectAudit(articleId, comment);
        }
    }

    @Override
    public void onCanceled(String businessId, String reason) {
        articleService.cancelAudit(Long.valueOf(businessId));
    }
}