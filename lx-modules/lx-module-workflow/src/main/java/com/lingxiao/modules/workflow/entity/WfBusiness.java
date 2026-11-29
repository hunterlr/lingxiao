package com.lingxiao.modules.workflow.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 业务单据与流程实例的绑定（wf_business）。
 *
 * <p>唯一键 (business_type, business_id) 保证一个单据同时只能挂一个流程；
 * {@code status} 进终态后不再回调，天然幂等。</p>
 */
@Data
@TableName("wf_business")
public class WfBusiness implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(value = "id", type = IdType.ASSIGN_ID)
    private Long id;

    private String businessType;

    private Long businessId;

    private String processKey;

    private String processInstanceId;

    /** running / completed / rejected / canceled */
    private String status;

    private String title;

    private Long createBy;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}