// 把 MySQL 迁移转成 PostgreSQL 版本。
// 用法：node tools/sql-convert/convert-to-postgres.mjs [--check]
// 输出：<module>/src/main/resources/db/migration-postgresql/<module>/Vxxx__*.sql
// 注意：不能放在 db/migration/<module>/postgresql 下——Flyway 递归扫描，
// MySQL 启动时会把两套 V1 都当迁移。
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '../..');
const modulesDir = path.join(root, 'lx-modules');
const onlyCheck = process.argv.includes('--check');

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
  [/datetime\s*\(/i, 'datetime(n)'],
  [/\bNOW\(/, 'NOW()'],
  [/\b(long|medium|tiny)text\b/i, 'text 变体'],
  [/ON\s+DUPLICATE\s+KEY/i, 'ON DUPLICATE KEY'],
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

// 把语句开头的 -- 注释和正文分开，正文压成一行
function peel(stmt) {
  const lines = stmt.split('\n');
  let i = 0;
  while (i < lines.length && (/^\s*--/.test(lines[i]) || !lines[i].trim())) i++;
  return {
    comment: lines.slice(0, i).join('\n'),
    body: lines.slice(i).join('\n').replace(/\s*\n\s*/g, ' ').replace(/\s+/g, ' ').trim(),
  };
}

function convertType(text) {
  return text
    .replace(/datetime\s*\(\s*3\s*\)/gi, 'timestamp(3)')
    .replace(/\bdatetime\b/gi, 'timestamp')
    .replace(/\bNOW\s*\(\s*3?\s*\)/gi, 'now()')
    // UUID_SHORT() 只是给示例数据造 bigint 主键；PG 用 52 位随机数替代
    .replace(/\bUUID_SHORT\s*\(\s*\)/gi, '(floor(random() * 9007199254740991))::bigint')
    .replace(/\b(long|medium|tiny)text\b/gi, 'text')
    // MySQL 的 IF(cond, a, b) -> CASE WHEN；生成列里会用到
    .replace(/\bIF\s*\(([^()]*),\s*([^(),]+),\s*([^()]*)\)/gi,
      (m, cond, a, b) => `CASE WHEN ${cond.trim()} THEN ${a.trim()} ELSE ${b.trim()} END`);
}

function splitComment(text) {
  const m = text.match(/\s+COMMENT\s+'((?:[^']|'')*)'\s*,?\s*$/i);
  if (!m) return { text, comment: null };
  const cleaned = text.slice(0, m.index).replace(/,\s*$/, '');
  return { text: cleaned, comment: m[1].replace(/''/g, "'") };
}

function quote(s) {
  return `'${s.replace(/''/g, "'")}'`;
}

function convertCreateTable(body, indexOut) {
  const head = body.match(/^CREATE TABLE\s+(?:IF NOT EXISTS\s+)?(\w+)\s*\(([\s\S]*)\)\s*ENGINE=([\s\S]*);$/i);
  if (!head) return null;
  const [, name, colsBody, engineTail] = head;
  const tableComment = engineTail.match(/COMMENT\s*=\s*'((?:[^']|'')*)'/i);
  const cols = [];
  const constraints = [];
  const comments = [];
  for (let item of colsBody.split('\n').flatMap(splitTopLevel).map((l) => l.trim()).filter(Boolean)) {
    if (/^PRIMARY\s+KEY/i.test(item)) { constraints.push(item.replace(/,$/, '')); continue; }
    const uk = item.match(/^UNIQUE\s+KEY\s+(\w+)\s*\(([^)]*)\)$/i);
    if (uk) { constraints.push(`CONSTRAINT ${uk[1]} UNIQUE (${uk[2]})`); continue; }
    const idx = item.match(/^(?:KEY|INDEX)\s+(\w+)\s*\(([^)]*)\)$/i);
    if (idx) { indexOut.push(`CREATE INDEX ${idx[1]} ON ${name} (${idx[2]});`); continue; }
    if (/^CONSTRAINT/i.test(item)) { constraints.push(item.replace(/,$/, '')); continue; }
    const { text, comment } = splitComment(item);
    if (comment !== null) comments.push([name, text.split(/\s+/)[0], comment]);
    cols.push(convertType(text));
  }
  const all = [...cols, ...constraints]
    .map((l, i, arr) => `  ${l}${i === arr.length - 1 ? '' : ','}`).join('\n');
  const lines = [`CREATE TABLE ${name} (\n${all}\n);`];
  if (tableComment) lines.push(`COMMENT ON TABLE ${name} IS ${quote(tableComment[1])};`);
  for (const [t, c, cm] of comments) lines.push(`COMMENT ON COLUMN ${t}.${c} IS ${quote(cm)};`);
  return lines.join('\n');
}

function convertUpdateJoin(body) {
  const m = body.match(/^UPDATE\s+(\w+)\s+(\w+)\s+JOIN\s+(\w+)\s+(\w+)\s+ON\s+([\s\S]*?)\s+SET\s+([\s\S]*?)\s+WHERE\s+([\s\S]*);$/i);
  if (!m) return null;
  const [, t1, a1, t2, a2, on, set, where] = m;
  // PostgreSQL 的 UPDATE 不允许 SET 左边带表别名
  const setNoAlias = set.replace(new RegExp(`(^|,\\s*)${a1}\\.`, 'g'), '$1');
  return `UPDATE ${t1} ${a1} SET ${setNoAlias} FROM ${t2} ${a2} WHERE ${on} AND ${where};`;
}

function convertDeleteJoin(body) {
  const m = body.match(/^DELETE\s+(\w+)\s+FROM\s+(\w+)\s+(\w+)\s+JOIN\s+(\w+)\s+(\w+)\s+ON\s+([\s\S]*);$/i);
  if (!m) return null;
  const [, , t1, a1, t2, a2, on] = m;
  return `DELETE FROM ${t1} ${a1} USING ${t2} ${a2} WHERE ${on};`;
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

function convertAlter(body) {
  const head = body.match(/^ALTER TABLE\s+(\w+)\s+([\s\S]*);$/i);
  if (!head) throw new Error('无法解析 ALTER TABLE -> ' + body.slice(0, 80));
  const [, table, actionsRaw] = head;
  const stmts = [];
  for (let action of splitTopLevel(actionsRaw.replace(/\s+AFTER\s+\w+/gi, ''))) {
    action = convertType(action.trim()).replace(/,$/, '');
    if (!action) continue;
    const modify = action.match(/^MODIFY\s+COLUMN\s+(\w+)\s+([\s\S]*)$/i);
    if (modify) {
      const [, col, def] = modify;
      const { text, comment } = splitComment(def);
      const type = text.replace(/\s*(NOT NULL|NULL)\s*$/i, '').trim();
      stmts.push(`ALTER TABLE ${table} ALTER COLUMN ${col} TYPE ${type};`);
      if (/\sNOT NULL\s*$/i.test(text)) stmts.push(`ALTER TABLE ${table} ALTER COLUMN ${col} SET NOT NULL;`);
      if (comment !== null) stmts.push(`COMMENT ON COLUMN ${table}.${col} IS ${quote(comment)};`);
      continue;
    }
    const dropIdx = action.match(/^DROP\s+(?:INDEX|KEY)\s+(\w+)$/i);
    if (dropIdx) { stmts.push(`DROP INDEX IF EXISTS ${dropIdx[1]};`); continue; }
    const uk = action.match(/^ADD\s+UNIQUE\s+(?:KEY|INDEX)\s+(\w+)\s*\(([^)]*)\)$/i);
    if (uk) { stmts.push(`ALTER TABLE ${table} ADD CONSTRAINT ${uk[1]} UNIQUE (${uk[2]});`); continue; }
    const idx = action.match(/^ADD\s+(?:KEY|INDEX)\s+(\w+)\s*\(([^)]*)\)$/i);
    if (idx) { stmts.push(`CREATE INDEX ${idx[1]} ON ${table} (${idx[2]});`); continue; }
    const add = action.match(/^ADD\s+COLUMN\s+(\w+)\s+([\s\S]*)$/i);
    if (add) {
      const [, col, def] = add;
      const { text, comment } = splitComment(def);
      stmts.push(`ALTER TABLE ${table} ADD COLUMN ${col} ${text.trim()};`);
      if (comment !== null) stmts.push(`COMMENT ON COLUMN ${table}.${col} IS ${quote(comment)};`);
      continue;
    }
    stmts.push(`ALTER TABLE ${table} ${action};`);
  }
  return stmts.join('\n');
}

const report = [];
for (const mod of fs.readdirSync(modulesDir).sort()) {
  const base = path.join(modulesDir, mod, 'src/main/resources/db/migration');
  if (!fs.existsSync(base)) continue;
  const sub = mod.replace(/^lx-module-/, '');
  const srcDir = path.join(base, sub);
  if (!fs.existsSync(srcDir)) continue;
  const outDir = path.join(modulesDir, mod, 'src/main/resources/db/migration-postgresql', sub);
  const files = fs.readdirSync(srcDir).filter((f) => f.endsWith('.sql')).sort();
  if (!files.length) continue;
  if (!onlyCheck) fs.mkdirSync(outDir, { recursive: true });
  for (const f of files) {
    const sql = fs.readFileSync(path.join(srcDir, f), 'utf8').replace(/\r\n?/g, '\n');
    const indexOut = [];
    const parts = [];
    for (const stmt of splitStatements(sql)) {
      const { comment, body } = peel(stmt);
      let out = null;
      if (/^CREATE TABLE/i.test(body)) {
        out = convertCreateTable(body, indexOut);
        if (!out) throw new Error(`${f}: 无法解析 CREATE TABLE -> ${body.slice(0, 80)}`);
      } else if (/^ALTER TABLE/i.test(body)) {
        out = convertAlter(body);
      } else if (/^UPDATE\s+\w+\s+\w+\s+JOIN/i.test(body)) {
        out = convertUpdateJoin(body);
        if (!out) throw new Error(`${f}: 无法解析 UPDATE ... JOIN -> ${body.slice(0, 80)}`);
      } else if (/^DELETE\s+\w+\s+FROM\s+\w+\s+\w+\s+JOIN/i.test(body)) {
        out = convertDeleteJoin(body);
        if (!out) throw new Error(`${f}: 无法解析 DELETE ... JOIN -> ${body.slice(0, 80)}`);
      } else if (/^INSERT IGNORE/i.test(body)) {
        out = convertType(body)
          .replace(/^INSERT\s+IGNORE\s+INTO/i, 'INSERT INTO')
          .replace(/;\s*$/, ' ON CONFLICT DO NOTHING;');
      } else {
        out = convertType(body);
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
    if (!onlyCheck) fs.writeFileSync(path.join(outDir, f), out);
  }
  console.log(`${sub}: ${files.length} 个 -> ${path.relative(root, outDir)}`);
}

if (report.length) {
  console.log(`\n!! 残留 ${report.length} 处：`);
  for (const r of report.slice(0, 40)) console.log('   ' + r);
  process.exitCode = 1;
} else {
  console.log('\n无 MySQL 专有残留');
}