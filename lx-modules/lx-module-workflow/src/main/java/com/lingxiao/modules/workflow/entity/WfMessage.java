package com.lingxiao.modules.workflow.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 工作流站内信（wf_message）。
 *
 * <p>只在“指定人任务”上产生：候选组任务群发会打扰整个部门，靠待办列表即可。</p>
 */
@Data
@TableName("wf_message")
public class WfMessage implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(value = "msg_id", type = IdType.ASSIGN_ID)
    private Long msgId;

    private Long userId;

    /** task / result / return / urge */
    private String msgType;

    private String title;

    private String content;

    private String bizType;

    /** 流程实例 ID（数字字符串），点击消息可跳到对应待办 */
    private String bizId;

    private String readFlag;

    private LocalDateTime readTime;

    private LocalDateTime createTime;
}