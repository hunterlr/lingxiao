package com.lingxiao.modules.workflow.support;

import com.lingxiao.modules.workflow.dto.OpinionGroupVO;
import com.lingxiao.modules.workflow.dto.OpinionItemVO;
import com.lingxiao.modules.workflow.dto.TimelineVO;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 把时间线按节点聚合成意见汇总。
 *
 * <p>纯函数，不碰引擎：分组顺序按节点第一次出现的顺序，组内按时间先后。
 * “发起”没有节点 key，不进汇总；{@code completed} 只数“同意”，
 * 驳回 / 退回 / 未办理都不算已办，页面的 x/y 才不会被虚高。</p>
 */
public final class OpinionAssembler {

    private static final String ACTION_APPROVE = "同意";

    private static final String TIME_UNKNOWN = "";

    private OpinionAssembler() {
    }

    public static List<OpinionGroupVO> assemble(List<TimelineVO> timeline) {
        Map<String, OpinionGroupVO> groups = new LinkedHashMap<>();
        if (timeline == null) {
            return new ArrayList<>();
        }
        for (TimelineVO item : timeline) {
            if (item.getTaskDefinitionKey() == null) {
                continue;
            }
            OpinionGroupVO group = groups.computeIfAbsent(item.getTaskDefinitionKey(), key -> {
                OpinionGroupVO created = new OpinionGroupVO();
                created.setTaskDefinitionKey(key);
                created.setNodeName(item.getNodeName());
                return created;
            });
            OpinionItemVO row = new OpinionItemVO();
            row.setAssignee(item.getAssignee());
            row.setAssigneeName(item.getAssigneeName());
            row.setAction(item.getAction());
            row.setComment(item.getComment());
            row.setTime(item.getTime() == null ? TIME_UNKNOWN : item.getTime().toString());
            group.getItems().add(row);
            group.setTotal(group.getItems().size());
            if (ACTION_APPROVE.equals(item.getAction())) {
                group.setCompleted(group.getCompleted() + 1);
            }
        }
        return new ArrayList<>(groups.values());
    }
}