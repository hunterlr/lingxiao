package com.lingxiao.framework.module;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * 多库迁移目录：非 MySQL 用平行目录 db/migration-<vendor>/<module>；
 * MySQL 只扫 db/migration/<module>，绝不碰厂商目录。
 */
@DisplayName("ModuleMigrationLocations 厂商目录")
class ModuleMigrationLocationsVendorTest {

    private LxModuleProperties properties() {
        LxModuleProperties properties = new LxModuleProperties();
        properties.getModules().put("cms", switchOn());
        return properties;
    }

    private LxModuleProperties.ModuleSwitch switchOn() {
        LxModuleProperties.ModuleSwitch item = new LxModuleProperties.ModuleSwitch();
        item.setEnabled(true);
        return item;
    }

    @Test
    @DisplayName("PostgreSQL 使用 db/migration-postgresql/<module>")
    void vendorDirectoryIsParallelTree() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "postgresql", path -> true);

        assertThat(locations).contains("classpath:db/migration-postgresql/cms");
        assertThat(locations).doesNotContain("classpath:db/migration/cms");
    }

    @Test
    @DisplayName("厂商目录不存在时跳过，不回落到 MySQL 脚本")
    void missingVendorDirectoryIsSkipped() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "dm",
                path -> !path.startsWith("db/migration-dm/"));

        assertThat(locations).isEmpty();
    }

    @Test
    @DisplayName("达梦使用 db/migration-dm/<module>")
    void dmDirectoryIsParallelTree() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "dm", path -> true);

        assertThat(locations).contains("classpath:db/migration-dm/cms");
        assertThat(locations).doesNotContain("classpath:db/migration/cms");
    }

    @Test
    @DisplayName("MySQL 只扫 db/migration/<module>")
    void mysqlNeverUsesVendorDirectory() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "mysql", path -> true);

        assertThat(locations).contains("classpath:db/migration/cms");
        assertThat(locations).doesNotContain("classpath:db/migration-postgresql/cms");
    }
}