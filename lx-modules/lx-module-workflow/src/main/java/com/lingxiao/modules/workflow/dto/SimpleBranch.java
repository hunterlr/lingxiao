package com.lingxiao.modules.workflow.dto;

import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.Data;

import java.io.Serializable;
import java.util.ArrayList;
import java.util.List;

/**
 * 条件分支：{@code field operator value} 生成 JUEL 表达式。
 *
 * <p>JSON 里的 {@code default} 是 Java 关键字，用 {@link #isDefault} 接收。</p>
 */
@Data
public class SimpleBranch implements Serializable {

    private static final long serialVersionUID = 1L;

    private String name;

    /** 默认分支不写条件表达式，且必须排在最后。 */
    @JsonProperty("default")
    private Boolean isDefault;

    private String field;

    /** 白名单：&gt; &gt;= &lt; &lt;= == != */
    private String operator;

    private String value;

    /** 分支内的节点，可为空（直接走汇合）。 */
    private List<SimpleNode> nodes = new ArrayList<>();
}