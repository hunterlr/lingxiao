package com.lingxiao.common.mybatis.config;

import com.baomidou.mybatisplus.annotation.DbType;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.BlockAttackInnerInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.OptimisticLockerInnerInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.PaginationInnerInterceptor;
import com.lingxiao.common.core.db.DatabaseVendor;
import com.lingxiao.common.core.db.DatabaseVendors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import javax.sql.DataSource;
import java.sql.Connection;

/**
 * MyBatis-Plus 插件配置。
 *
 * <p>三个插件缺一不可：</p>
 * <ol>
 *   <li><b>分页</b>：所有列表接口统一分页，禁止把全表查出来再内存分页；</li>
 *   <li><b>乐观锁</b>：配合 {@code @Version}，防止并发编辑互相覆盖；</li>
 *   <li><b>防全表更新</b>：拦截没有 where 条件的 update / delete，避免误操作清库。</li>
 * </ol>
 *
 * <p>分页方言由 {@link DatabaseVendor} 决定：配置 {@code lx.db.vendor} 优先，
 * 否则读 JDBC 元数据；识别不了直接启动失败，不猜。</p>
 */
@Configuration
public class MybatisPlusConfig {

    @Bean
    public DatabaseVendor databaseVendor(DataSource dataSource,
                                         @Value("${lx.db.vendor:}") String configured) {
        try (Connection connection = dataSource.getConnection()) {
            String productName = connection.getMetaData().getDatabaseProductName();
            return DatabaseVendors.resolve(configured, productName);
        } catch (IllegalStateException e) {
            throw e;
        } catch (Exception e) {
            throw new IllegalStateException("识别数据库厂商失败：" + e.getMessage(), e);
        }
    }

    @Bean
    public MybatisPlusInterceptor mybatisPlusInterceptor(DatabaseVendor vendor) {
        MybatisPlusInterceptor interceptor = new MybatisPlusInterceptor();
        interceptor.addInnerInterceptor(new PaginationInnerInterceptor(dbTypeOf(vendor)));
        interceptor.addInnerInterceptor(new OptimisticLockerInnerInterceptor());
        interceptor.addInnerInterceptor(new BlockAttackInnerInterceptor());
        return interceptor;
    }

    private DbType dbTypeOf(DatabaseVendor vendor) {
        switch (vendor) {
            case POSTGRESQL:
                return DbType.POSTGRE_SQL;
            case DM:
                return DbType.DM;
            case KINGBASE:
                return DbType.KINGBASE_ES;
            case MYSQL:
            default:
                return DbType.MYSQL;
        }
    }
}