package com.lingxiao.framework.config;

import com.lingxiao.common.core.db.DatabaseVendor;
import com.lingxiao.framework.module.LxModuleProperties;
import com.lingxiao.framework.module.ModuleMigrationLocations;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.flyway.FlywayConfigurationCustomizer;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.io.ClassPathResource;

import java.util.List;

/**
 * 框架自动装配入口。
 *
 * <p>只做配置绑定与基础设施装配，不扫描业务包。业务 Bean 由 {@code lx-boot} 的
 * {@code @SpringBootApplication(scanBasePackages = "com.lingxiao")} 统一扫描。</p>
 */
@Slf4j
@Configuration
@EnableConfigurationProperties(LxModuleProperties.class)
public class LxFrameworkAutoConfiguration {

    /** 与 Flyway 迁移目录同一套约定：{@code db/migration/...} */
    private static final String MIGRATION_ROOT = "db/migration/";

    /**
     * 按模块开关与数据库厂商裁剪 Flyway 迁移目录。
     *
     * <p>关闭的模块不扫描它的 {@code db/migration/<code>}，避免“模块关了还在建表”。
     * 厂商子目录存在时优先用它；MySQL 仍走模块目录本身，已有库的 checksum 不受影响。
     * history 表也按厂商分开，避免同一库切厂商时历史串台。</p>
     */
    @Bean
    public FlywayConfigurationCustomizer lxFlywayLocationsCustomizer(LxModuleProperties properties,
                                                                     ObjectProvider<DatabaseVendor> vendorProvider) {
        DatabaseVendor vendor = vendorProvider.getIfAvailable(() -> DatabaseVendor.MYSQL);
        return configuration -> {
            List<String> locations = ModuleMigrationLocations.build(properties, vendor.getCode(),
                    this::migrationPathExists);
            if (!locations.isEmpty()) {
                configuration.locations(locations.toArray(new String[0]));
            }
            configuration.table(vendor.getHistoryTable());
            log.info("Flyway 迁移目录（模块开关 + 厂商 {}）: {}，history 表：{}",
                    vendor.getCode(), locations, vendor.getHistoryTable());
        };
    }

    private boolean migrationPathExists(String relativePath) {
        // 非 MySQL 的平行目录是 db/migration-<vendor>/<module>，不能只看 db/migration/ 前缀
        String path = relativePath.startsWith("db/") ? relativePath : MIGRATION_ROOT + relativePath;
        return new ClassPathResource(path).exists();
    }
}