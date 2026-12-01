/**
 * 把 MySQL 迁移转成达梦 DM8 版本。
 * 用法：node tools/sql-convert/convert-to-dm.mjs [--check]
 * 输出：<module>/src/main/resources/db/migration-dm/<module>/Vxxx__*.sql
 *       deploy/sql/lingxiao-1.4.0-dm.sql（按版本号串起来的整库脚本）
 *
 * 注意：
 *   - 不能放在 db/migration/<module>/dm 下——Flyway 会递归扫描模块目录，
 *     MySQL 启动时会把两套 V1 都当迁移（与 PostgreSQL 那次同一个坑）。
 *   - DM8 没有经过实机验证，本脚本只保证“语法层面按 DM/Oracle 习惯产出”，
 *     结构化差异见 docs/14 §17.12。
 */
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '../..');
const modulesDir = path.join(root, 'lx-modules');
const onlyCheck = process.argv.includes('--check');
const DM_DIR = 'migration-dm';
const SEED_SEQUENCE = 'seq_lx_seed';

const leftovers = [
  [/ENGINE\s*=/, 'ENGINE='],
  [/DEFAULT\s+CHARSET/i, 'CHARSET'],
  [/COMMENT\s*=/, 'COMMENT='],
  [/\bCOMMENT\s+'/, 'inline COMMENT'],
  [/UNIQUE\s+KEY/i, 'UNIQUE KEY'],
  [/^\s*(KEY|INDEX)\s+\w+\s*\(/im, 'inline KEY'],
  [/\bAFTER\s+\w+/i, 'AFTER 子句'],
  [/INSERT\s+IGNORE/i, 'INSERT IGNORE'],
  [/\bMODIFY\s+COLUMN/i, 'MODIFY COLUMN'],
  [/\bdatetime\s*\(/i, 'datetime(n)'],
  [/\bNOW\s*\(/i, 'NOW()'],
  [/\b(long|medium|tiny)text\b/i, 'text 变体'],
  [/\bON\s+DUPLICATE\s+KEY/i, 'ON DUPLICATE KEY'],
  [/\bUUID_SHORT\s*\(/i, 'UUID_SHORT()'],
  [/\bIFNULL\s*\(/i, 'IFNULL()'],
  [/\bIF\s*\(/i, 'IF()'],
  [/::\s*bigint/i, 'PG 的 ::bigint'],
  [/ON\s+CONFLICT/i, 'PG 的 ON CONFLICT'],
  [/\bLIMIT\s+\d/i, 'LIMIT'],
  [/`/, '反引号'],
];

function splitStatements(sql) {
  const out = [];
  let buf = '';
  for (const line of sql.split('\n')) {
    buf += line + '\n';
    if (line.trimEnd().endsWith(';')) {
      out.push(buf.trim());
      buf = '';
    }
  }
  if (buf.trim()) out.push(buf.trim());
  return out;
}

/** 把语句开头的 -- 注释和正文分开，正文压成一行 */
function peel(stmt) {
  const lines = stmt.split('\n');
  let i = 0;
  while (i < lines.length && (/^\s*--/.test(lines[i]) || !lines[i].trim())) i++;
  return {
    comment: lines.slice(0, i).join('\n'),
    body: lines.slice(i).join('\n').replace(/\s*\n\s*/g, ' ').replace(/\s+/g, ' ').trim(),
  };
}

// 只按括号外的逗号切分，避免 varchar(20,2) 之类被切开
function splitTopLevel(s) {
  const out = [];
  let depth = 0, cur = '', inQuote = false;
  for (const ch of s) {
    if (ch === "'") inQuote = !inQuote;
    if (!inQuote) {
      if (ch === '(') depth++;
      if (ch === ')') depth--;
      if (ch === ',' && depth === 0) { out.push(cur); cur = ''; continue; }
    }
    cur += ch;
  }
  if (cur.trim()) out.push(cur);
  return out;
}

function quote(s) {
  return `'${s.replace(/''/g, "'")}'`;
}

/** 列定义末尾的行内 COMMENT 'x' */
function splitComment(text) {
  const m = text.match(/\s+COMMENT\s+'((?:[^']|'')*)'\s*,?\s*$/i);
  if (!m) return { text, comment: null };
  const cleaned = text.slice(0, m.index).replace(/,\s*$/, '');
  return { text: cleaned, comment: m[1].replace(/''/g, "'") };
}

/** 值/表达式层面的改写 */
function dmValue(text) {
  return text
    .replace(/\bNOW\s*\(\s*3?\s*\)/gi, 'CURRENT_TIMESTAMP')
    .replace(/\bCURRENT_TIMESTAMP\s*\(\s*3\s*\)/gi, 'CURRENT_TIMESTAMP')
    .replace(/\bIFNULL\s*\(/gi, 'NVL(')
    .replace(/\bUUID_SHORT\s*\(\s*\)/gi, `${SEED_SEQUENCE}.NEXTVAL`)
    .replace(/\bIF\s*\(([^()]*),\s*([^(),]+),\s*([^()]*)\)/gi,
      (m, cond, a, b) => `CASE WHEN ${cond.trim()} THEN ${a.trim()} ELSE ${b.trim()} END`);
}

/** 列定义层面的类型映射 */
function dmColumnDef(text) {
  return dmValue(text)
    .replace(/\b(bigint|int|integer|smallint)\s+unsigned\b/gi, (m, t) => t)
    .replace(/\btinyint\s*\(\s*\d+\s*\)/gi, 'SMALLINT')
    .replace(/\btinyint\b/gi, 'SMALLINT')
    .replace(/\b(int|integer|bigint|smallint)\s*\(\s*\d+\s*\)/gi, '$1')
    .replace(/\bdatetime\s*\(\s*3\s*\)/gi, 'TIMESTAMP(3)')
    .replace(/\bdatetime\b/gi, 'TIMESTAMP')
    .replace(/\b(long|medium|tiny)text\b/gi, 'CLOB')
    .replace(/\btext\b/gi, 'CLOB')
    .replace(/\bjson\b/gi, 'CLOB')
    // DM/Oracle 的 LOB 列不允许 DEFAULT（哪怕是 NULL），去掉
    .replace(/\bCLOB\b([^,]*?)\s+DEFAULT\s+NULL\b/gi, 'CLOB$1')
    .replace(/\bCHARACTER\s+SET\s+\w+/gi, '')
    .replace(/\bCOLLATE\s+\w+/gi, '')
    .replace(/\bAUTO_INCREMENT\b/gi, '')
    .replace(/\bON\s+UPDATE\s+CURRENT_TIMESTAMP\b/gi, '')
    .replace(/\s{2,}/g, ' ')
    .trim();
}

function convertCreateTable(body, indexOut) {
  const head = body.match(/^CREATE TABLE\s+(?:IF NOT EXISTS\s+)?(\w+)\s*\(([\s\S]*)\)\s*([^;]*);$/i);
  if (!head) return null;
  const [, name, colsBody, tail] = head;
  const tableComment = tail.match(/COMMENT\s*=\s*'((?:[^']|'')*)'/i);
  const cols = [];
  const constraints = [];
  const comments = [];
  for (let item of colsBody.split('\n').flatMap(splitTopLevel).map((l) => l.trim()).filter(Boolean)) {
    if (/^PRIMARY\s+KEY/i.test(item)) { constraints.push(item.replace(/,\s*$/, '')); continue; }
    const uk = item.match(/^UNIQUE\s+KEY\s+(\w+)\s*\(([^)]*)\)$/i);
    if (uk) { constraints.push(`CONSTRAINT ${uk[1]} UNIQUE (${uk[2]})`); continue; }
    const idx = item.match(/^(?:KEY|INDEX)\s+(\w+)\s*\(([^)]*)\)$/i);
    if (idx) { indexOut.push(`CREATE INDEX ${idx[1]} ON ${name} (${idx[2]});`); continue; }
    if (/^CONSTRAINT/i.test(item)) { constraints.push(item.replace(/,\s*$/, '')); continue; }
    const { text, comment } = splitComment(item);
    if (comment !== null) comments.push([name, text.trim().split(/\s+/)[0], comment]);
    cols.push(dmColumnDef(text));
  }
  const all = [...cols, ...constraints]
    .map((l, i, arr) => `  ${l}${i === arr.length - 1 ? '' : ','}`).join('\n');
  const lines = [`CREATE TABLE ${name} (\n${all}\n);`];
  if (tableComment) lines.push(`COMMENT ON TABLE ${name} IS ${quote(tableComment[1])};`);
  for (const [t, c, cm] of comments) lines.push(`COMMENT ON COLUMN ${t}.${c} IS ${quote(cm)};`);
  return lines.join('\n');
}

/**
 * 多行 VALUES 拆成单行：DM 默认按 Oracle 习惯，
 * `VALUES (..),(..)` 不一定接受，拆开最稳。
 */
function convertInsert(body) {
  const single = body.replace(/^INSERT\s+IGNORE\s+INTO/i, 'INSERT INTO');
  const m = single.match(/^INSERT\s+INTO\s+([\s\S]*?)\s+VALUES\s+([\s\S]*);$/i);
  if (!m) return dmValue(single);
  const [, head, values] = m;
  const rows = splitTopLevel(values).map((v) => v.trim()).filter(Boolean);
  return rows.map((row) => `INSERT INTO ${head} VALUES ${dmValue(row)};`).join('\n');
}

/** DM 的多表 DELETE 写法与 MySQL 不同，用 ROWID + 子查询改写 */
function convertDeleteJoin(body) {
  const m = body.match(/^DELETE\s+(\w+)\s+FROM\s+(\w+)\s+(\w+)\s+JOIN\s+(\w+)\s+(\w+)\s+ON\s+([\s\S]*);$/i);
  if (!m) return null;
  const [, , t1, a1, t2, a2, on] = m;
  return `DELETE FROM ${t1} WHERE ROWID IN (SELECT ${a1}.ROWID FROM ${t1} ${a1} JOIN ${t2} ${a2} ON ${on});`;
}

/**
 * DM 不支持 MySQL 的 UPDATE ... JOIN，改写成相关子查询：
 *   UPDATE T A JOIN U B ON ... SET A.c = expr WHERE W
 *   -> UPDATE T A SET A.c = (SELECT expr FROM U B WHERE ...)
 *      WHERE W AND EXISTS (SELECT 1 FROM U B WHERE ...)
 */
function convertUpdateJoin(body) {
  const m = body.match(/^UPDATE\s+(\w+)\s+(\w+)\s+JOIN\s+(\w+)\s+(\w+)\s+ON\s+([\s\S]*?)\s+SET\s+([\s\S]*?)\s+WHERE\s+([\s\S]*);$/i);
  if (!m) return null;
  const [, t1, a1, t2, a2, on, set, where] = m;
  const assignments = splitTopLevel(set).map((s) => {
    const kv = s.match(/^\s*([\w.]+)\s*=\s*([\s\S]+)$/);
    if (!kv) throw new Error('无法解析 UPDATE JOIN 的 SET 子句 -> ' + s.trim().slice(0, 60));
    return `${kv[1].trim()} = (SELECT ${kv[2].trim()} FROM ${t2} ${a2} WHERE ${on})`;
  });
  return `UPDATE ${t1} ${a1} SET ${assignments.join(', ')} WHERE ${where} AND EXISTS (SELECT 1 FROM ${t2} ${a2} WHERE ${on});`;
}

function convertAlter(body) {
  const head = body.match(/^ALTER TABLE\s+(\w+)\s+([\s\S]*);$/i);
  if (!head) throw new Error('无法解析 ALTER TABLE -> ' + body.slice(0, 80));
  const [, table, actionsRaw] = head;
  const stmts = [];
  for (let action of splitTopLevel(actionsRaw.replace(/\s+AFTER\s+\w+/gi, ''))) {
    action = action.trim().replace(/,$/, '');
    if (!action) continue;

    const add = action.match(/^ADD\s+(?:COLUMN\s+)?(\w+)\s+([\s\S]*)$/i);
    const modify = action.match(/^MODIFY\s+(?:COLUMN\s+)?(\w+)\s+([\s\S]*)$/i);
    const addUk = action.match(/^ADD\s+UNIQUE\s+(?:KEY|INDEX)\s+(\w+)\s*\(([^)]*)\)$/i);
    const addIdx = action.match(/^ADD\s+(?:KEY|INDEX)\s+(\w+)\s*\(([^)]*)\)$/i);
    const dropIdx = action.match(/^DROP\s+(?:INDEX|KEY)\s+(\w+)$/i);
    const dropCol = action.match(/^DROP\s+COLUMN\s+(\w+)$/i);

    if (addUk) { stmts.push(`ALTER TABLE ${table} ADD CONSTRAINT ${addUk[1]} UNIQUE (${addUk[2]});`); continue; }
    if (addIdx) { stmts.push(`CREATE INDEX ${addIdx[1]} ON ${table} (${addIdx[2]});`); continue; }
    if (dropIdx) { stmts.push(`DROP INDEX ${dropIdx[1]};`); continue; }
    if (dropCol) { stmts.push(`ALTER TABLE ${table} DROP COLUMN ${dropCol[1]};`); continue; }

    if (modify) {
      const [, col, def] = modify;
      const { text, comment } = splitComment(def);
      stmts.push(`ALTER TABLE ${table} MODIFY (${col} ${dmColumnDef(text)});`);
      if (comment !== null) stmts.push(`COMMENT ON COLUMN ${table}.${col} IS ${quote(comment)};`);
      continue;
    }
    if (add && !/^CONSTRAINT\b/i.test(action) && !/^PRIMARY\b/i.test(action)) {
      const [, col, def] = add;
      const { text, comment } = splitComment(def);
      stmts.push(`ALTER TABLE ${table} ADD (${col} ${dmColumnDef(text)});`);
      if (comment !== null) stmts.push(`COMMENT ON COLUMN ${table}.${col} IS ${quote(comment)};`);
      continue;
    }
    stmts.push(`ALTER TABLE ${table} ${dmValue(action)};`);
  }
  return stmts.join('\n');
}

const outputs = [];
const report = [];

for (const mod of fs.readdirSync(modulesDir).sort()) {
  const base = path.join(modulesDir, mod, 'src/main/resources/db/migration');
  if (!fs.existsSync(base)) continue;
  const sub = mod.replace(/^lx-module-/, '');
  const srcDir = path.join(base, sub);
  if (!fs.existsSync(srcDir)) continue;
  const outDir = path.join(modulesDir, mod, 'src/main/resources/db', DM_DIR, sub);
  const files = fs.readdirSync(srcDir).filter((f) => f.endsWith('.sql')).sort();
  if (!files.length) continue;
  if (!onlyCheck) fs.mkdirSync(outDir, { recursive: true });

  for (const f of files) {
    const sql = fs.readFileSync(path.join(srcDir, f), 'utf8').replace(/\r\n?/g, '\n');
    const indexOut = [];
    const parts = [];
    for (const stmt of splitStatements(sql)) {
      const { comment, body } = peel(stmt);
      let out;
      if (/^CREATE TABLE/i.test(body)) {
        const converted = convertCreateTable(body, indexOut);
        if (!converted) throw new Error(`${f}: 无法解析 CREATE TABLE -> ${body.slice(0, 80)}`);
        out = converted;
      } else if (/^ALTER TABLE/i.test(body)) {
        out = convertAlter(body);
      } else if (/^DELETE\s+\w+\s+FROM\s+\w+\s+\w+\s+JOIN/i.test(body)) {
        out = convertDeleteJoin(body);
        if (!out) throw new Error(`${f}: 无法解析 DELETE ... JOIN -> ${body.slice(0, 80)}`);
      } else if (/^UPDATE\s+\w+\s+\w+\s+JOIN/i.test(body)) {
        out = convertUpdateJoin(body);
        if (!out) throw new Error(`${f}: 无法解析 UPDATE ... JOIN -> ${body.slice(0, 80)}`);
      } else if (/^INSERT\s+/i.test(body)) {
        out = convertInsert(body);
      } else {
        out = dmValue(body);
      }
      parts.push((comment ? comment + '\n' : '') + out);
    }
    let out = parts.join('\n\n') + '\n';
    if (indexOut.length) out = out.replace(/\n*$/, '\n\n') + indexOut.join('\n') + '\n';

    const codeOnly = out.replace(/^\s*--.*$/gm, '');
    for (const [re, name] of leftovers) {
      const m = codeOnly.match(re);
      if (m) report.push(`${sub}/${f}: 残留 ${name} -> ${m[0].trim().slice(0, 60)}`);
    }
    const version = Number((f.match(/^V(\d+)__/) || [])[1] || 0);
    outputs.push({ module: sub, file: f, version, sql: out, outDir, needsSequence: out.includes(`${SEED_SEQUENCE}.NEXTVAL`) });
  }
  console.log(`${sub}: ${files.length} 个 -> ${path.relative(root, outDir)}`);
}

if (report.length) {
  console.error('\n转换后仍有 MySQL 专有残留：');
  for (const line of report) console.error('  ' + line);
  process.exitCode = 1;
}

if (outputs.some((o) => o.needsSequence)) {
  const target = outputs.slice().sort((a, b) => a.version - b.version || a.module.localeCompare(b.module))[0];
  target.sql = `-- 示例数据里的 UUID_SHORT() 在 DM 用序列替代\nCREATE SEQUENCE ${SEED_SEQUENCE} START WITH 900000000000000000 INCREMENT BY 1;\n\n` + target.sql;
}

if (!onlyCheck) {
  for (const o of outputs) fs.writeFileSync(path.join(o.outDir, o.file), o.sql);

  const ordered = outputs.slice().sort((a, b) => a.version - b.version || a.module.localeCompare(b.module));
  const header = [
    '-- 凌霄 1.4.0 达梦 DM8 整库脚本（由 tools/sql-convert/convert-to-dm.mjs 生成）',
    '--',
    '-- 用法：disql SYSDBA/SYSDBA@127.0.0.1:5236 `deploy/sql/lingxiao-1.4.0-dm.sql`',
    '-- 前提：',
    '--   1. 库按“按字符计长”创建（LENGTH_IN_CHAR=1），否则中文可能超出 varchar 长度；',
    '--   2. 在全新库执行，脚本按一次性安装设计（已去掉 INSERT IGNORE 的幂等语义）；',
    '--   3. 执行完后不要再让 Flyway 跑同一套迁移（Flyway 7 Community 不支持 DM）。',
    '--',
    '-- 注意：DM8 未经实机验证，详见 docs/14 §17.12。',
    '',
  ].join('\n');
  const body = ordered.map((o) => `-- ===== V${o.version} ${o.module} / ${o.file} =====\n${o.sql}`).join('\n');
  const target = path.join(root, 'deploy/sql/lingxiao-1.4.0-dm.sql');
  fs.writeFileSync(target, header + body);
  console.log(`整库脚本 -> ${path.relative(root, target)}`);
}

console.log(report.length ? '\n转换完成，但有残留（见上）。' : '\n转换完成，无 MySQL 专有残留。');