package com.lingxiao.common.core.db;

/**
 * 厂商识别：配置优先，其次 JDBC 元数据；都不认识就启动失败，不允许“猜”。
 */
public final class DatabaseVendors {

    private DatabaseVendors() {
    }

    /**
     * @param configured    {@code lx.db.vendor} 配置值，可空
     * @param productName   {@code DatabaseMetaData.getDatabaseProductName()}
     * @return 解析出的厂商
     * @throws IllegalStateException 配置值非法或产品名不认识
     */
    public static DatabaseVendor resolve(String configured, String productName) {
        boolean hasConfig = configured != null && !configured.trim().isEmpty();
        if (hasConfig) {
            DatabaseVendor vendor = DatabaseVendor.ofCode(configured);
            if (vendor == null) {
                throw new IllegalStateException("不认识的 lx.db.vendor=" + configured
                        + "，可选：mysql / postgresql / dm / kingbase");
            }
            return vendor;
        }
        DatabaseVendor vendor = DatabaseVendor.ofProductName(productName);
        if (vendor == null) {
            throw new IllegalStateException("无法识别数据库厂商：" + productName
                    + "；请显式配置 lx.db.vendor");
        }
        return vendor;
    }
}