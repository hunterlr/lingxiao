package com.lingxiao.framework.module;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * 多库迁移目录：厂商子目录存在时优先，MySQL 永远走模块目录本身。
 */
@DisplayName("ModuleMigrationLocations 厂商子目录")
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
    @DisplayName("PostgreSQL 优先使用 db/migration/<module>/postgresql")
    void vendorDirectoryTakesPrecedence() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "postgresql",
                path -> !path.endsWith("/postgresql") ? pathExists(path) : true);

        assertThat(locations).contains(
                "classpath:db/migration/cms/postgresql");
        assertThat(locations).doesNotContain("classpath:db/migration/cms");
    }

    @Test
    @DisplayName("厂商目录不存在时回落到模块目录")
    void fallsBackToModuleDirectory() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "dm",
                path -> pathExists(path) && !path.endsWith("/dm"));

        assertThat(locations).contains("classpath:db/migration/cms");
    }

    @Test
    @DisplayName("MySQL 即使存在同名子目录也不使用，避免历史 checksum 对不上")
    void mysqlNeverUsesVendorSubdirectory() {
        List<String> locations = ModuleMigrationLocations.build(properties(), "mysql", path -> true);

        assertThat(locations).contains("classpath:db/migration/cms");
        assertThat(locations).doesNotContain("classpath:db/migration/cms/mysql");
    }

    private boolean pathExists(String path) {
        return path.equals("db/migration/system")
                || path.equals("db/migration/file")
                || path.equals("db/migration/cms");
    }
}