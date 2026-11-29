package com.lingxiao.modules.workflow.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 委托规则（wf_delegate）。
 *
 * <p>委托人请假时把审批交给代理人；一个委托人同一时段只允许一条启用规则。</p>
 */
@Data
@TableName("wf_delegate")
public class WfDelegate implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(value = "delegate_id", type = IdType.ASSIGN_ID)
    private Long delegateId;

    /** 委托人（任务原 assignee） */
    private Long delegatorId;

    /** 代理人（实际办理的人） */
    private Long delegateUserId;

    private LocalDateTime startTime;

    private LocalDateTime endTime;

    /** 空 = 全部流程；非空 = 只代理该流程 key */
    private String processKey;

    /** 0 启用 / 1 停用 */
    private String status;

    private String remark;

    private Long createBy;

    private LocalDateTime createTime;

    private Long updateBy;

    private LocalDateTime updateTime;
}