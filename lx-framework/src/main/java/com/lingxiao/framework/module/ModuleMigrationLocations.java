package com.lingxiao.framework.module;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.function.Predicate;
import java.util.stream.Collectors;

/**
 * 按模块开关与数据库厂商拼装 Flyway 迁移目录。
 *
 * <p>约定：模块编码 = 目录名，例如 {@code cms} → {@code classpath:db/migration/cms}。
 * 基座模块 {@code system} / {@code file} 永远参与；其它模块只有
 * {@code lx.module.modules.<code>.enabled=true} 且目录真实存在时才加入。</p>
 *
 * <p>多库：非 MySQL 厂商用平行目录 {@code db/migration-<vendor>/<module>}，
 * 不用模块目录下的子目录——Flyway 会递归扫描模块目录，{@code db/migration/cms}
 * 里若放 {@code postgresql/} 子目录，MySQL 启动时会把两套 V1 都当迁移，
 * 报 “Found more than one migration with version 1”。MySQL 永远只扫
 * {@code db/migration/<module>}。</p>
 */
public final class ModuleMigrationLocations {

    private ModuleMigrationLocations() {
    }

    /**
     * MySQL 兼容入口：只关心模块目录是否存在。
     *
     * @param properties 模块开关
     * @param directoryExists 判断 {@code db/migration/<moduleCode>} 是否存在
     */
    public static List<String> build(LxModuleProperties properties, Predicate<String> directoryExists) {
        return build(properties, "mysql", path -> directoryExists.test(path.substring("db/migration/".length())));
    }

    /**
     * @param properties 模块开关
     * @param vendorCode 厂商编码（mysql / postgresql / dm / kingbase）
     * @param directoryExists 判断相对路径（如 {@code db/migration/cms/postgresql}）是否存在
     * @return 可直接传给 Flyway 的 locations，顺序固定为 system、file、其余按编码排序
     */
    public static List<String> build(LxModuleProperties properties, String vendorCode,
                                     Predicate<String> directoryExists) {
        List<String> codes = new ArrayList<>();
        codes.add("system");
        codes.add("file");
        // 多语言模块用 lx.module.i18n.enabled 单独控制；关闭时不扫描 i18n 目录
        if (properties.getI18n() != null && properties.getI18n().isEnabled()) {
            codes.add("i18n");
        }

        properties.getModules().entrySet().stream()
                .filter(entry -> entry.getValue().isEnabled())
                .map(Map.Entry::getKey)
                .sorted()
                .filter(code -> !codes.contains(code))
                .forEach(codes::add);

        return codes.stream()
                .map(code -> resolveLocation(code, vendorCode, directoryExists))
                .filter(location -> location != null)
                .collect(Collectors.toList());
    }

    private static String resolveLocation(String code, String vendorCode,
                                          Predicate<String> directoryExists) {
        boolean mysql = vendorCode == null || "mysql".equalsIgnoreCase(vendorCode);
        if (mysql) {
            String dir = "db/migration/" + code;
            return directoryExists.test(dir) ? "classpath:" + dir : null;
        }
        // 非 MySQL：只认平行目录；缺失即跳过，绝不回落到 MySQL 脚本
        String dir = "db/migration-" + vendorCode + "/" + code;
        return directoryExists.test(dir) ? "classpath:" + dir : null;
    }
}