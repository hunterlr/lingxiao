package com.lingxiao.common.core.db;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * 厂商识别：配置优先、产品名兜底、认不出就报错。
 */
class DatabaseVendorsTest {

    @Test
    void configuredValueWins() {
        assertEquals(DatabaseVendor.POSTGRESQL,
                DatabaseVendors.resolve("postgresql", "MySQL"));
        assertEquals(DatabaseVendor.DM, DatabaseVendors.resolve("dm", null));
        assertEquals(DatabaseVendor.MYSQL, DatabaseVendors.resolve("mysql", "PostgreSQL"));
    }

    @Test
    void productNameFallback() {
        assertEquals(DatabaseVendor.MYSQL, DatabaseVendors.resolve("", "MySQL"));
        assertEquals(DatabaseVendor.MYSQL, DatabaseVendors.resolve(null, "MariaDB"));
        assertEquals(DatabaseVendor.POSTGRESQL, DatabaseVendors.resolve(null, "PostgreSQL"));
        assertEquals(DatabaseVendor.DM, DatabaseVendors.resolve(null, "DM DBMS"));
        assertEquals(DatabaseVendor.KINGBASE, DatabaseVendors.resolve(null, "KingbaseES"));
    }

    @Test
    void unknownValuesFailFast() {
        assertThrows(IllegalStateException.class, () -> DatabaseVendors.resolve("oracle", "Oracle"));
        assertThrows(IllegalStateException.class, () -> DatabaseVendors.resolve("", "SQLite"));
        assertThrows(IllegalStateException.class, () -> DatabaseVendors.resolve(null, null));
    }

    @Test
    void historyTableKeepsMysqlDefault() {
        assertEquals("flyway_schema_history", DatabaseVendor.MYSQL.getHistoryTable());
        assertEquals("flyway_postgresql_history", DatabaseVendor.POSTGRESQL.getHistoryTable());
        assertEquals("flyway_dm_history", DatabaseVendor.DM.getHistoryTable());
        assertEquals("flyway_kingbase_history", DatabaseVendor.KINGBASE.getHistoryTable());
    }

    @Test
    void codeParsingIsCaseInsensitive() {
        assertEquals(DatabaseVendor.POSTGRESQL, DatabaseVendor.ofCode(" PG "));
        assertEquals(DatabaseVendor.DM, DatabaseVendor.ofCode("DaMeng"));
        assertNull(DatabaseVendor.ofCode("oracle"));
    }
}