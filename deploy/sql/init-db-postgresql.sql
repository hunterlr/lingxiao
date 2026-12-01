-- =====================================================================
-- 凌霄 · 数据库初始化（PostgreSQL 12~16）
-- =====================================================================
-- 只建角色、库与 schema 权限；业务表由应用启动时的 Flyway 自动创建
-- （lx.db.vendor=postgresql 或按元数据自动识别）。
--
-- 用法：
--   psql -U postgres -f deploy/sql/init-db-postgresql.sql
--
-- 执行前把 CHANGE_ME 换成真实密码，并与应用的 DB_PASSWORD 保持一致。
-- 连接串必须带 stringtype=unspecified，否则写 jsonb 列会报类型不匹配：
--   jdbc:postgresql://127.0.0.1:5432/lingxiao?stringtype=unspecified
-- =====================================================================

-- 1. 角色（幂等）
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'lingxiao') THEN
    CREATE ROLE lingxiao LOGIN PASSWORD 'CHANGE_ME';
  END IF;
END
$$;

-- 2. 数据库（CREATE DATABASE 不能在事务块里，用 \gexec 做幂等）
SELECT 'CREATE DATABASE lingxiao OWNER lingxiao ENCODING ''UTF8'' TEMPLATE template0'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'lingxiao')
\gexec

\connect lingxiao

-- 3. schema 权限：表都建在 public，owner 是 lingxiao
GRANT ALL ON SCHEMA public TO lingxiao;

-- 4. 生产建议限制来源网段（在 pg_hba.conf 里配置），不要只靠密码