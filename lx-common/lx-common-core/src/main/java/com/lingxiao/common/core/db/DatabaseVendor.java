package com.lingxiao.common.core.db;

/**
 * 支持的数据库厂商。
 *
 * <p>{@code code} 同时用于 Flyway 迁移子目录（{@code db/migration/<module>/<code>}）。
 * {@code historyTable} 按厂商分表：MySQL 沿用历史表名，不动已有部署；
 * 其它厂商各用一张，避免同一库切厂商时历史串台。</p>
 */
public enum DatabaseVendor {

    MYSQL("mysql", "flyway_schema_history"),

    POSTGRESQL("postgresql", "flyway_postgresql_history"),

    DM("dm", "flyway_dm_history"),

    KINGBASE("kingbase", "flyway_kingbase_history");

    private final String code;

    private final String historyTable;

    DatabaseVendor(String code, String historyTable) {
        this.code = code;
        this.historyTable = historyTable;
    }

    public String getCode() {
        return code;
    }

    public String getHistoryTable() {
        return historyTable;
    }

    /** 按配置值解析：mysql / postgresql / pg / dm / kingbase */
    public static DatabaseVendor ofCode(String code) {
        if (code == null || code.trim().isEmpty()) {
            return null;
        }
        String value = code.trim().toLowerCase();
        if ("mysql".equals(value) || "mariadb".equals(value)) {
            return MYSQL;
        }
        if ("postgresql".equals(value) || "postgres".equals(value) || "pg".equals(value)) {
            return POSTGRESQL;
        }
        if ("dm".equals(value) || "dameng".equals(value)) {
            return DM;
        }
        if ("kingbase".equals(value) || "kingbasees".equals(value)) {
            return KINGBASE;
        }
        return null;
    }

    /** 按 JDBC 元数据里的产品名解析；识别不了返回 null，由调用方决定报错 */
    public static DatabaseVendor ofProductName(String productName) {
        if (productName == null) {
            return null;
        }
        String value = productName.toLowerCase();
        if (value.contains("mysql") || value.contains("mariadb")) {
            return MYSQL;
        }
        if (value.contains("postgres")) {
            return POSTGRESQL;
        }
        if (value.contains("dm dbms") || value.contains("dameng")
                || "dm".equals(value.trim())) {
            return DM;
        }
        if (value.contains("kingbase")) {
            return KINGBASE;
        }
        return null;
    }
}