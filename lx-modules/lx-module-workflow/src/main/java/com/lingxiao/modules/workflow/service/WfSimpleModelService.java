package com.lingxiao.modules.workflow.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.lingxiao.common.core.enums.ErrorCode;
import com.lingxiao.common.core.exception.ServiceException;
import com.lingxiao.modules.workflow.dto.FormField;
import com.lingxiao.modules.workflow.dto.FormSchema;
import com.lingxiao.modules.workflow.dto.ProcessDefVO;
import com.lingxiao.modules.workflow.dto.SimpleBranch;
import com.lingxiao.modules.workflow.dto.SimpleModel;
import com.lingxiao.modules.workflow.dto.SimpleNode;
import com.lingxiao.modules.workflow.entity.WfForm;
import com.lingxiao.modules.workflow.entity.WfProcessDef;
import com.lingxiao.modules.workflow.mapper.WfProcessDefMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * 简易审批流：校验 simpleModel、转换成 BPMN 部署、保存 / 回显原始 JSON。
 *
 * <p>只支持「发起 → 审批 → 单层条件分支 → 结束」。会签、或签、抄送、并行网关
 * 不在简易模型里，需要这些能力请用专业模式（bpmn-js）。</p>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class WfSimpleModelService {

    private static final Pattern KEY = Pattern.compile("^[A-Za-z][A-Za-z0-9_]{1,63}$");
    private static final Pattern VAR = Pattern.compile("^[A-Za-z_][A-Za-z0-9_]*$");
    private static final Pattern NUMERIC = Pattern.compile("^-?\\d+(\\.\\d+)?$");
    private static final int MAX_NODES = 30;
    private static final int MAX_DEPTH = 3;

    private static final String STRATEGY_USER = "user";
    private static final String STRATEGY_INITIATOR = "initiator";
    private static final String STRATEGY_ROLE = "role";
    private static final String STRATEGY_DEPT = "dept";
    private static final String STRATEGY_DEPT_LEADER = "deptLeader";
    private static final String STRATEGY_POST = "post";
    private static final String STRATEGY_EXPRESSION = "expression";

    private static final String XML_HEADER = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
            + "<definitions xmlns=\"http://www.omg.org/spec/BPMN/20100524/MODEL\"\n"
            + "             xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\"\n"
            + "             xmlns:flowable=\"http://flowable.org/bpmn\"\n"
            + "             xmlns:bpmndi=\"http://www.omg.org/spec/BPMN/20100524/DI\"\n"
            + "             xmlns:dc=\"http://www.omg.org/spec/DD/20100524/DC\"\n"
            + "             xmlns:di=\"http://www.omg.org/spec/DD/20100524/DI\"\n"
            + "             targetNamespace=\"http://lingxiao.com/workflow\">\n";

    private final WfProcessService processService;
    private final WfFormService formService;
    private final WfProcessDefMapper defMapper;
    private final ObjectMapper objectMapper;

    /** 保存并部署；成功后回写 simple_model。 */
    public ProcessDefVO save(SimpleModel model, Long operatorId) {
        if (model == null) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "模型不能为空");
        }
        Map<String, FormField> fields = validate(model);
        String xml = convert(model, fields);
        ProcessDefVO vo = processService.importBpmn(
                model.getProcessKey() + ".bpmn20.xml",
                xml.getBytes(StandardCharsets.UTF_8),
                model.getCategoryKey(),
                model.getRemark(),
                model.getFormKey(),
                operatorId);
        try {
            WfProcessDef def = defMapper.selectById(vo.getDefId());
            if (def != null) {
                def.setSimpleModel(objectMapper.writeValueAsString(model));
                defMapper.updateById(def);
                vo.setSimple(true);
            }
        } catch (Exception e) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "流程已部署但模型保存失败：" + e.getMessage());
        }
        log.info("简易流程 {} 已部署 v{}", model.getProcessKey(), vo.getProcessVersion());
        return vo;
    }

    /** 读取简易模型；专业模式创建的流程返回 400，提示走专业模式。 */
    public SimpleModel detail(Long defId) {
        WfProcessDef def = defMapper.selectById(defId);
        if (def == null || !"0".equals(def.getDelFlag())) {
            throw new ServiceException(ErrorCode.NOT_FOUND, "流程不存在");
        }
        if (!StringUtils.hasText(def.getSimpleModel())) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "该流程由专业模式创建，请使用 BPMN 设计器编辑");
        }
        try {
            return objectMapper.readValue(def.getSimpleModel(), SimpleModel.class);
        } catch (Exception e) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "简易模型解析失败：" + e.getMessage());
        }
    }

    // ---------------------------------------------------------------- 校验

    private Map<String, FormField> validate(SimpleModel model) {
        if (!StringUtils.hasText(model.getProcessKey()) || !KEY.matcher(model.getProcessKey()).matches()) {
            throw new ServiceException(ErrorCode.BAD_REQUEST,
                    "流程标识需以字母开头，只含字母、数字、下划线，长度 2~64");
        }
        if (!StringUtils.hasText(model.getName()) || model.getName().trim().length() > 50) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "流程名称必填，且不超过 50 字");
        }
        List<SimpleNode> nodes = model.getNodes();
        if (nodes == null || nodes.size() < 3) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "至少需要「发起 + 1 个审批 + 结束」");
        }
        if (total(nodes) > MAX_NODES) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "节点总数不能超过 " + MAX_NODES + " 个");
        }
        if (!"start".equals(typeOf(nodes.get(0))) || !"end".equals(typeOf(nodes.get(nodes.size() - 1)))) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "第一个节点必须是发起，最后一个必须是结束");
        }

        Map<String, FormField> fields = formFields(model.getFormKey());
        int approvers = validateNodes(nodes.subList(1, nodes.size() - 1), fields, 1);
        if (approvers == 0) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "至少需要一个审批节点");
        }
        return fields;
    }

    private int validateNodes(List<SimpleNode> nodes, Map<String, FormField> fields, int depth) {
        if (depth > MAX_DEPTH) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "条件分支最多嵌套 " + MAX_DEPTH + " 层");
        }
        int approvers = 0;
        for (SimpleNode node : nodes) {
            String type = typeOf(node);
            if ("approver".equals(type)) {
                validateApprover(node, fields);
                approvers++;
            } else if ("condition".equals(type)) {
                approvers += validateCondition(node, fields, depth);
            } else {
                throw new ServiceException(ErrorCode.BAD_REQUEST, "简易设计器不支持节点类型：" + type);
            }
        }
        return approvers;
    }

    private void validateApprover(SimpleNode node, Map<String, FormField> fields) {
        String strategy = node.getStrategy();
        String value = node.getValue() == null ? "" : node.getValue().trim();
        if (!StringUtils.hasText(value)) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "审批节点「" + label(node) + "」缺少审批人");
        }
        if (STRATEGY_USER.equals(strategy)) {
            requireNumeric(value, "指定人员的用户 ID");
        } else if (STRATEGY_INITIATOR.equals(strategy)) {
            if (!VAR.matcher(value).matches()) {
                throw new ServiceException(ErrorCode.BAD_REQUEST, "「发起人自选」需要填写表单里的用户字段 key");
            }
            FormField field = fields.get(value);
            if (field == null) {
                throw new ServiceException(ErrorCode.BAD_REQUEST,
                        "表单里没有字段 " + value + "，请先绑定表单或改选其它策略");
            }
            if (!"user".equals(field.getType())) {
                throw new ServiceException(ErrorCode.BAD_REQUEST,
                        "字段 " + value + " 不是人员字段，不能用于「发起人自选」");
            }
        } else if (STRATEGY_ROLE.equals(strategy) || STRATEGY_DEPT.equals(strategy)
                || STRATEGY_DEPT_LEADER.equals(strategy) || STRATEGY_POST.equals(strategy)) {
            requireNumeric(value, "角色 / 部门 / 岗位 ID");
        } else if (STRATEGY_EXPRESSION.equals(strategy)) {
            if (!value.startsWith("${") || !value.endsWith("}")) {
                throw new ServiceException(ErrorCode.BAD_REQUEST, "表达式需要写成 ${变量}");
            }
        } else {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "未知的审批人策略：" + strategy);
        }
    }

    private int validateCondition(SimpleNode node, Map<String, FormField> fields, int depth) {
        List<SimpleBranch> branches = node.getBranches();
        if (branches == null || branches.size() < 2 || branches.size() > 5) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "条件节点「" + label(node) + "」需要 2~5 个分支");
        }
        int defaults = 0;
        int approvers = 0;
        for (int i = 0; i < branches.size(); i++) {
            SimpleBranch branch = branches.get(i);
            boolean isDefault = Boolean.TRUE.equals(branch.getIsDefault());
            if (isDefault) {
                defaults++;
                if (i != branches.size() - 1) {
                    throw new ServiceException(ErrorCode.BAD_REQUEST, "默认分支必须排在最后");
                }
            } else {
                validateBranchExpression(branch, fields, node);
            }
            if (branch.getNodes() != null) {
                approvers += validateNodes(branch.getNodes(), fields, depth + 1);
            }
        }
        if (defaults != 1) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "条件节点「" + label(node) + "」必须且只能有一个默认分支");
        }
        return approvers;
    }

    private void validateBranchExpression(SimpleBranch branch, Map<String, FormField> fields, SimpleNode node) {
        String fieldKey = branch.getField();
        if (!StringUtils.hasText(fieldKey)) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "条件节点「" + label(node) + "」有分支未选择字段");
        }
        FormField field = fields.get(fieldKey);
        if (field == null) {
            throw new ServiceException(ErrorCode.BAD_REQUEST,
                    "表单里没有字段 " + fieldKey + "，请先绑定表单");
        }
        String op = branch.getOperator();
        if (op == null || !(">".equals(op) || ">=".equals(op) || "<".equals(op)
                || "<=".equals(op) || "==".equals(op) || "!=".equals(op))) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "不支持的比较符：" + op);
        }
        if (!StringUtils.hasText(branch.getValue())) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, "条件值不能为空");
        }
        boolean numericOp = ">".equals(op) || ">=".equals(op) || "<".equals(op) || "<=".equals(op);
        if (numericOp) {
            if (!"number".equals(field.getType())) {
                throw new ServiceException(ErrorCode.BAD_REQUEST,
                        "字段 " + fieldKey + " 不是数字，不能使用 " + op);
            }
            requireNumeric(branch.getValue(), "条件值");
        }
    }

    private void requireNumeric(String value, String label) {
        if (!NUMERIC.matcher(value).matches()) {
            throw new ServiceException(ErrorCode.BAD_REQUEST, label + "必须是数字");
        }
    }

    private Map<String, FormField> formFields(String formKey) {
        Map<String, FormField> fields = new HashMap<>();
        if (!StringUtils.hasText(formKey)) {
            return fields;
        }
        WfForm form = formService.mustPublished(formKey);
        FormSchema schema = formService.schemaOf(form, form.getVersion());
        if (schema != null && schema.getFields() != null) {
            for (FormField field : schema.getFields()) {
                fields.put(field.getKey(), field);
            }
        }
        return fields;
    }

    private int total(List<SimpleNode> nodes) {
        int n = 0;
        for (SimpleNode node : nodes) {
            n++;
            if (node.getBranches() != null) {
                for (SimpleBranch branch : node.getBranches()) {
                    if (branch.getNodes() != null) {
                        n += total(branch.getNodes());
                    }
                }
            }
        }
        return n;
    }

    private String typeOf(SimpleNode node) {
        return node == null || node.getType() == null ? "" : node.getType();
    }

    private String label(SimpleNode node) {
        return StringUtils.hasText(node.getName()) ? node.getName() : "未命名";
    }

    // ------------------------------------------------------------ 转 BPMN

    private String convert(SimpleModel model, Map<String, FormField> fields) {
        Ctx ctx = new Ctx(model.getProcessKey());
        ctx.xml.append(XML_HEADER);
        ctx.xml.append("  <process id=\"").append(esc(model.getProcessKey()))
                .append("\" name=\"").append(esc(model.getName())).append("\" isExecutable=\"true\">\n");

        ctx.emitEvent("start", "startEvent", "发起");
        List<SimpleNode> nodes = model.getNodes();
        String prev = "start";
        for (SimpleNode node : nodes.subList(1, nodes.size() - 1)) {
            String entry = ctx.emitBody(node, fields, 1);
            ctx.emitFlow(prev, entry, null, null);
            prev = ctx.exitOf(entry);
        }
        ctx.emitEvent("end", "endEvent", "结束");
        ctx.emitFlow(prev, "end", null, null);
        ctx.flushEdges();

        ctx.xml.append("  </process>\n");
        ctx.xml.append("  <bpmndi:BPMNDiagram id=\"diagram\">\n");
        ctx.xml.append("    <bpmndi:BPMNPlane bpmnElement=\"").append(esc(model.getProcessKey())).append("\">\n");
        ctx.xml.append(ctx.di);
        ctx.xml.append("    </bpmndi:BPMNPlane>\n");
        ctx.xml.append("  </bpmndi:BPMNDiagram>\n");
        ctx.xml.append("</definitions>\n");
        return ctx.xml.toString();
    }

    /** 生成状态：顺序生成 id、DI 和连线。 */
    private static final class Ctx {

        private final StringBuilder xml = new StringBuilder();
        private final StringBuilder di = new StringBuilder();
        private final Map<String, String> exits = new HashMap<>();
        private final Map<String, int[]> shapes = new LinkedHashMap<>();
        private final java.util.List<String[]> edges = new java.util.ArrayList<>();
        private final String processKey;
        private int approveSeq;
        private int gwSeq;
        private int flowSeq;
        private int y = 60;

        private Ctx(String processKey) {
            this.processKey = processKey;
        }

        private String exitOf(String entry) {
            String exit = exits.get(entry);
            return exit == null ? entry : exit;
        }

        private void emitEvent(String id, String tag, String name) {
            xml.append("    <").append(tag).append(" id=\"").append(id).append("\" name=\"")
                    .append(name).append("\"/>\n");
            shape(id, 36, 36, 212);
        }

        private String emitBody(SimpleNode node, Map<String, FormField> fields, int depth) {
            if ("approver".equals(node.getType())) {
                return emitApprover(node);
            }
            if ("condition".equals(node.getType())) {
                return emitCondition(node, fields, depth);
            }
            throw new ServiceException(ErrorCode.BAD_REQUEST, "简易设计器不支持节点类型：" + node.getType());
        }

        private String emitApprover(SimpleNode node) {
            String id = "approve_" + (++approveSeq);
            String name = node.getName() == null || node.getName().trim().isEmpty() ? "审批" : node.getName();
            String strategy = node.getStrategy();
            String value = node.getValue() == null ? "" : node.getValue().trim();
            xml.append("    <userTask id=\"").append(id).append("\" name=\"").append(esc(name)).append("\"");
            if (WfSimpleModelService.STRATEGY_USER.equals(strategy)) {
                xml.append(" flowable:assignee=\"").append(esc(value)).append("\"");
            } else if (WfSimpleModelService.STRATEGY_INITIATOR.equals(strategy)) {
                xml.append(" flowable:assignee=\"${").append(esc(value)).append("}\"");
            } else if (WfSimpleModelService.STRATEGY_EXPRESSION.equals(strategy)) {
                xml.append(" flowable:assignee=\"").append(esc(value)).append("\"");
            } else {
                xml.append(" flowable:candidateGroups=\"").append(esc(strategy)).append(":").append(esc(value))
                        .append("\"");
            }
            xml.append("/>\n");
            shape(id, 100, 80, 180);
            return id;
        }

        private String emitCondition(SimpleNode node, Map<String, FormField> fields, int depth) {
            String gid = "gw_" + (++gwSeq);
            String jid = gid + "_join";
            String defaultFlow = "f_" + gid + "_default";
            String name = node.getName() == null || node.getName().trim().isEmpty() ? "条件" : node.getName();
            xml.append("    <exclusiveGateway id=\"").append(gid).append("\" name=\"").append(esc(name))
                    .append("\" default=\"").append(defaultFlow).append("\"/>\n");
            shape(gid, 40, 40, 210);
            xml.append("    <exclusiveGateway id=\"").append(jid).append("\"/>\n");
            shape(jid, 40, 40, 210);
            exits.put(gid, jid);

            int index = 0;
            for (SimpleBranch branch : node.getBranches()) {
                boolean isDefault = Boolean.TRUE.equals(branch.getIsDefault());
                String flowId = isDefault ? defaultFlow : "f_" + gid + "_" + index;
                String cond = isDefault ? null : expression(branch, fields);
                if (branch.getNodes() == null || branch.getNodes().isEmpty()) {
                    emitFlow(gid, jid, cond, flowId);
                } else {
                    String prev = gid;
                    String firstCond = cond;
                    String firstFlow = flowId;
                    for (SimpleNode child : branch.getNodes()) {
                        String entry = emitBody(child, fields, depth + 1);
                        emitFlow(prev, entry, firstCond, firstFlow);
                        prev = exitOf(entry);
                        firstCond = null;
                        firstFlow = null;
                    }
                    emitFlow(prev, jid, null, null);
                }
                index++;
            }
            return gid;
        }

        private void emitFlow(String from, String to, String condition, String flowId) {
            String id = flowId != null ? flowId : "f_" + (++flowSeq);
            xml.append("    <sequenceFlow id=\"").append(id).append("\" sourceRef=\"").append(from)
                    .append("\" targetRef=\"").append(to).append("\"");
            if (condition == null) {
                xml.append("/>\n");
            } else {
                xml.append(">\n      <conditionExpression xsi:type=\"tFormalExpression\"><![CDATA[")
                        .append(condition).append("]]></conditionExpression>\n    </sequenceFlow>\n");
            }
            edges.add(new String[]{id, from, to});
        }

        private void shape(String id, int w, int h, int x) {
            int[] box = new int[]{x, y, w, h};
            shapes.put(id, box);
            di.append("      <bpmndi:BPMNShape id=\"").append(id).append("_di\" bpmnElement=\"").append(id)
                    .append("\">\n        <dc:Bounds x=\"").append(x).append("\" y=\"").append(y)
                    .append("\" width=\"").append(w).append("\" height=\"").append(h).append("\"/>\n")
                    .append("      </bpmndi:BPMNShape>\n");
            y += 120;
        }

        private void flushEdges() {
            for (String[] edge : edges) {
                int[] s = shapes.get(edge[1]);
                int[] t = shapes.get(edge[2]);
                if (s == null || t == null) {
                    continue;
                }
                di.append("      <bpmndi:BPMNEdge id=\"").append(edge[0]).append("_di\" bpmnElement=\"")
                        .append(edge[0]).append("\">\n");
                if (t[1] >= s[1]) {
                    di.append(waypoint(s[0] + s[2] / 2, s[1] + s[3]))
                            .append(waypoint(t[0] + t[2] / 2, t[1]));
                } else {
                    di.append(waypoint(s[0] + s[2] / 2, s[1]))
                            .append(waypoint(t[0] + t[2] / 2, t[1] + t[3]));
                }
                di.append("      </bpmndi:BPMNEdge>\n");
            }
        }

        private String waypoint(int x, int y) {
            return "        <di:waypoint x=\"" + x + "\" y=\"" + y + "\"/>\n";
        }
    }

    private static String expression(SimpleBranch branch, Map<String, FormField> fields) {
        String var = branch.getField();
        String value = branch.getValue().trim();
        FormField field = fields.get(var);
        String literal;
        if ("number".equals(field.getType())) {
            literal = new BigDecimal(value).toPlainString();
        } else if ("switch".equals(field.getType())) {
            literal = Boolean.parseBoolean(value) ? "true" : "false";
        } else {
            literal = "'" + value.replace("\\", "\\\\").replace("'", "\\'") + "'";
        }
        return "${" + var + " " + branch.getOperator() + " " + literal + "}";
    }

    private static String esc(String value) {
        if (value == null) {
            return "";
        }
        return value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
                .replace("\"", "&quot;").replace("'", "&apos;");
    }
}