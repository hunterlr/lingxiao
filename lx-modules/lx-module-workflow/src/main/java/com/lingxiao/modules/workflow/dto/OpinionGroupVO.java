package com.lingxiao.modules.workflow.dto;

import lombok.Data;

import java.io.Serializable;
import java.util.ArrayList;
import java.util.List;

/**
 * 按节点聚合的意见：会签进度与逐人结论分开看。
 *
 * <p>{@code total} 是该节点出现过的任务数（含多轮与未办理），
 * {@code completed} 是其中“同意”过的数量，页面上显示 {@code 2/3}。</p>
 */
@Data
public class OpinionGroupVO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String nodeName;

    private String taskDefinitionKey;

    private int total;

    private int completed;

    private List<OpinionItemVO> items = new ArrayList<>();
}