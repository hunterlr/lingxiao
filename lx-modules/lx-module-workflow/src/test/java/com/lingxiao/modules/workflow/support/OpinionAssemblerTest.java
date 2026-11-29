package com.lingxiao.modules.workflow.support;

import com.lingxiao.modules.workflow.dto.OpinionGroupVO;
import com.lingxiao.modules.workflow.dto.TimelineVO;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 意见汇总：分组、进度、是否已办的判定。
 */
class OpinionAssemblerTest {

    private TimelineVO item(String key, String node, String action) {
        TimelineVO vo = new TimelineVO();
        vo.setTaskDefinitionKey(key);
        vo.setNodeName(node);
        vo.setAction(action);
        vo.setAssignee("1");
        vo.setAssigneeName("张三");
        return vo;
    }

    @Test
    void countersignProgressCountsApprovedOnly() {
        TimelineVO start = new TimelineVO();
        start.setNodeName("发起");
        start.setAction("发起");

        List<TimelineVO> timeline = Arrays.asList(
                start,
                item("countersign", "会签审批", "同意"),
                item("countersign", "会签审批", "同意"),
                item("countersign", "会签审批", "未办理"));

        List<OpinionGroupVO> groups = OpinionAssembler.assemble(timeline);

        assertEquals(1, groups.size());
        assertEquals("会签审批", groups.get(0).getNodeName());
        assertEquals(3, groups.get(0).getTotal());
        assertEquals(2, groups.get(0).getCompleted());
    }

    @Test
    void groupsKeepFirstAppearanceOrderAndSkipStart() {
        List<TimelineVO> timeline = new ArrayList<>();
        TimelineVO start = new TimelineVO();
        start.setNodeName("发起");
        start.setAction("发起");
        timeline.add(start);
        timeline.add(item("firstApprove", "一级审批", "同意"));
        timeline.add(item("secondApprove", "二级审批", "待办理"));
        timeline.add(item("firstApprove", "一级审批", "退回"));

        List<OpinionGroupVO> groups = OpinionAssembler.assemble(timeline);

        assertEquals(Arrays.asList("firstApprove", "secondApprove"),
                Arrays.asList(groups.get(0).getTaskDefinitionKey(), groups.get(1).getTaskDefinitionKey()));
        assertEquals(2, groups.get(0).getTotal());
        assertEquals(1, groups.get(0).getCompleted());
        assertEquals("退回", groups.get(0).getItems().get(1).getAction());
        assertEquals(0, groups.get(1).getCompleted());
    }

    @Test
    void emptyTimelineYieldsEmptyList() {
        assertTrue(OpinionAssembler.assemble(null).isEmpty());
        assertTrue(OpinionAssembler.assemble(new ArrayList<>()).isEmpty());
    }
}