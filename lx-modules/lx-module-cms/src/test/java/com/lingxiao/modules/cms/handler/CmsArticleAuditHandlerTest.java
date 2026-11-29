package com.lingxiao.modules.cms.handler;

import com.lingxiao.modules.cms.entity.CmsArticle;
import com.lingxiao.modules.cms.mapper.CmsArticleMapper;
import com.lingxiao.modules.cms.service.CmsArticleService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 文章审核回调：结果到文章状态的映射。
 */
class CmsArticleAuditHandlerTest {

    private CmsArticleService articleService;

    private CmsArticleMapper articleMapper;

    private CmsArticleAuditHandler handler;

    @BeforeEach
    void setUp() {
        articleService = mock(CmsArticleService.class);
        articleMapper = mock(CmsArticleMapper.class);
        handler = new CmsArticleAuditHandler(articleService, articleMapper);
    }

    @Test
    void approvedPublishesArticle() {
        handler.onFinished("12", "approved", "内容没问题");

        verify(articleService).approveAudit(12L, "内容没问题");
    }

    @Test
    void rejectedReturnsToDraft() {
        handler.onFinished("12", "rejected", "标题不规范");

        verify(articleService).rejectAudit(12L, "标题不规范");
    }

    @Test
    void canceledRestoresDraft() {
        handler.onCanceled("12", null);

        verify(articleService).cancelAudit(12L);
    }

    @Test
    void titleComesFromArticle() {
        CmsArticle article = new CmsArticle();
        article.setTitle("标题 A");
        when(articleMapper.selectById(12L)).thenReturn(article);

        assertEquals("标题 A", handler.titleOf("12"));
        assertEquals("cms_article", handler.businessType());
    }
}