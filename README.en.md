<div align="center">

# LingXiao 凌霄

**A batteries-included admin foundation: auth, permissions, files, jobs and code generation, ready on day one**

[![CI](https://github.com/hunterlr/lingxiao/actions/workflows/ci.yml/badge.svg)](https://github.com/hunterlr/lingxiao/actions/workflows/ci.yml)
[![JDK](https://img.shields.io/badge/JDK-8%20%7C%2011%20%7C%2017-blue)](docs/11-jdk-engineering.md)
[![Spring Boot](https://img.shields.io/badge/Spring%20Boot-2.7.18-6DB33F)](pom.xml)
[![Vue](https://img.shields.io/badge/Vue-3.5-42B883)](lx-ui-admin/package.json)
[![MySQL](https://img.shields.io/badge/MySQL-5.7%20%7C%208.0-4479A1)](deploy/sql/init-db.sql)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-336791)](docs/14-multi-database.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[中文](README.md) · [English](README.en.md)

</div>

---

LingXiao is a **modular monolith** foundation for back-office systems. It is not another scaffold that you throw away after generating a few CRUD pages. It closes the loops that actually eat weeks in every admin project — authentication and permissions, files and image pipelines, scheduled jobs, audit logs, code generation, deployment — so that application code can focus on its own domain.

**v1.0** (admin foundation), **v1.1** (CMS), **v1.2** (membership), **v1.3** (content portal), **v1.4** (localization and CMS templates) and **v1.5** (workflow: dynamic forms, countersign and conditional branches, business-entity review, in-app messages, reminders and delegation) are complete. Multi-database support has been verified against MySQL 8 and PostgreSQL 16. Every business capability is a pluggable module; SaaS multi-tenancy will plug in the same way without touching the core.

<p align="center">
  <img src="docs/images/14-dashboard-en.png" width="900" alt="LingXiao dashboard" />
</p>

> The admin UI ships in Chinese and English (`zh-CN` / `en-US`, switchable in the top bar). Backend messages live in the database since v1.4 and can be translated, published and rolled back from the admin UI; content-level translation is a later phase, see [docs/23-i18n-plan.md](docs/23-i18n-plan.md).

## Features

**Permissions**

- Full CRUD for users, roles, menus, departments, posts, dictionaries, settings and notices
- Menu-driven dynamic routing with button-level permission codes (`platform:system:user:add`)
- Five data scopes: all, custom departments, own department, own department and below, self only
- Department tree with drag-to-move subtree support

**Authentication & security**

- Image captcha with two switches: a startup flag and a runtime setting
- Account locked for 10 minutes after 5 consecutive failures; the counter lives in the database, not in cache
- Password policy in three levels (`off` / `basic` / `strong`), enforced on create, reset and self-service change
- Changing a password invalidates every session of that account; passwords are masked in audit logs
- Single session by default: a new login kicks the old one; multi-device login can be enabled in settings
- Deleting, disabling, or resetting a password immediately invalidates all sessions of that account
- Two-sided XSS sanitization for rich text (on write and on read, verified against the raw database row)

**File center**

- Upload, instant upload (dedup), search, rename with history, download; grid and thumbnail views
- Image pipeline: strip EXIF, auto-rotate by orientation, generate `thumb` (≤160px) and `medium` (≤800px) variants
- Public access via `/api/file/{fileId}?size=thumb|medium`; `StorageService` abstraction, local disk first

**Content management (v1.1 module)**

- Standalone `lx-module-cms`; setting `lx.module.modules.cms.enabled=false` removes endpoints, migrations, menus and frontend routes together
- Site → category tree → article → tag; a closure table powers multi-level trees and subtree filtering
- Draft / publish / take-offline state machine; publishing and unpublishing have their own permission codes
- Rich-text content is sanitized against a whitelist on both write and read, so preview matches the portal
- Referential guards for sites, categories and tags; tags never cross sites
- Logos and covers use a file-center image picker; selections store a `fileId`, external URLs still work
- Public read-only portal API `/api/portal/cms/**`: sites, navigation tree, tags, article list / detail / search; published content only
- Article recycle bin, scheduled publishing, content versions with rollback; recycled articles do not hold their slug
- Content models with a field designer (article / gallery / page), single pages, navigation trees, blocks and banners; the admin issues one-time tickets to preview drafts
- Template codes and themes (`list.*` / `detail.*` / `page.*`, three built-in themes); the portal maps codes to components and falls back to the default layout

**Content portal (v1.3, `lx-ui-portal`)**

- Nuxt 3 SSR with plain CSS and no UI framework: home, category, article, search, tag, single page, preview and 404
- Page-level `title / description / canonical / OG`, article JSON-LD, `sitemap.xml` / `robots.txt` / `rss.xml`
- Member registration / sign-in / password reset / profile / favorites / likes / comments; the token lives in a cookie, never in the URL
- `/api/**` is proxied same-origin by Nitro, so the browser never talks to the backend directly and deployment only changes environment variables
- Chinese and English UI with a header switch; copy keys can be published from the admin i18n workbench
- English pages keep the `/en` prefix in every internal link; switching language stays on the current page, and unpublished content translations fall back to the source

**Membership (v1.2 module)**

- Standalone `lx-module-member`; member token `lx-member-token` is fully isolated from the admin `lx-platform-token`
- Registration / sign-in / password reset / profile; captcha, password policy, lockout and rate limits are runtime configurable
- Idempotent favorite and like writes; public stats are anonymous, signed-in members also get their own state
- Comments are reviewed before publishing: portal submissions stay pending until approved; the comment switch takes effect at runtime in member settings
- Clear business errors when the member or comment switch is off; the portal degrades without blank pages
- Third-party login for 27 providers, enabled per platform in the admin with write-only credentials; one-time tickets exchange for the member token
- Third-party avatars are copied into the file center; accounts sharing a phone or email are never merged silently — the member confirms the binding, or an admin merges with an audit record
- In-app messages: comment review results notify the author automatically; the portal shows an unread badge and a message list, and admins can broadcast system notices to selected members
- Avatars upload straight into the file center (only `fileId` is stored); a "signed-in devices" panel lists IP and login time and can sign out a single device or all the others
- Signed-in phone / email change verifies ownership of the new value and asks for the current password when one is set

**Localization (v1.4 module)**

- Standalone `lx-module-i18n`; backend messages move from `messages*.properties` into the database: published DB value > resource bundle > default text
- Admin language management, a translation workbench (drafts / CSV import-export / coverage / missing keys), pack publish and rollback
- Drafts never reach production until published; rollback restores the snapshot; publish and rollback evict the cache immediately, other instances converge within 5 seconds
- Public `/api/portal/i18n/**` with `ETag`; disabling the module removes the `i18n_*` tables, endpoints and menus
- CMS content translated per language by hand: drafts stay private, unpublished languages fall back to the default; the admin "Translate" dialog copies the source as a starting point
- Configurable language addressing: `path` (`/en/article/1`, default) / `query` / `cookie`, plus configurable default language and whether it appears in the path; path mode emits hreflang and a multilingual sitemap

**Workflow (v1.5 module)**

- Standalone `lx-module-workflow` on Flowable 6.8 with hand-built configuration: disabling the module means no engine, no `ACT_*` tables, endpoints 404
- Process definitions: deploy BPMN, enable/disable, delete; a built-in two-step approval process is deployed on first enable
- Visual designer (bpmn-js): create on a canvas or edit a deployed process, element properties (assignee variable / candidate groups / form), download XML, save and deploy
- Dynamic forms: list-based field editor (9 field types), edit and publish separated, published snapshot; instances freeze their own form snapshot
- My tasks / completed / submitted (with timeline); approve, reject (ends the instance), withdraw before the next task is handled
- Multi-approver: countersign (ratio-based) and or-sign (first responder wins); exclusive gateways for amount-based branches
- Business integration: article "submit for review" starts a process; the article stays invisible while under review, then goes live on approval or returns to draft on rejection
- Assignee strategies: specific user / chosen by initiator / role / department (with sub-departments) / department leader / post / process expression, with claim; returning to the previous step while keeping variables; per-node opinion summary with countersign progress (x/y)
- Mobile H5 (`lx-ui-mobile`): sign-in, tasks, start, submitted, completed and detail/approval, all against the same admin API
- In-app messages (task arrived / result / returned), reminders with a 30-minute per-instance limit, and delegation with "acting for X" recorded in the opinion

**Operations & tooling**

- Scheduled jobs: Spring Task + database lock; create, enable/disable, run once, execution logs; no duplicate runs in a cluster
- Monitoring: online users (with force logout), server metrics (CPU / memory / JVM / disk), cache stats (Caffeine / Redis)
- Operation and login logs: paging, filtering, detail, clear
- Code generation: import table → configure columns → preview → download ZIP; 7 files plus executable menu SQL
- API docs: SpringDoc + Knife4j at `/doc.html`, with a copyable token for direct debugging

**UI**

- Light / dark / follow-system themes, 6 accent colors plus a free color picker, light or dark sidebar, stored in `localStorage`
- Element Plus theme variables fully overridden; tables, forms and dialogs follow the dark mode
- Two rich-text engines (wangEditor Next / UEditor Plus) switchable from a platform setting

**Engineering**

- Maven multi-module with auto-configuration and three-layer module switches; **disabled means not loaded** (beans, endpoints, migrations and frontend routes all go away)
- 394 unit tests in 67 test classes that need neither MySQL nor Redis; GitHub Actions covers JDK 8 / 11 / 17 plus the admin and portal builds
- One jar runs on JDK 8, 11 and 17
- Production profile and packaging scripts included: `java -jar` + Nginx; prod disables the generator, API docs and SQL logging

## Screenshots

| Login | Dashboard |
|:---:|:---:|
| <img src="docs/images/13-login-en.png" width="430" alt="Login" /> | <img src="docs/images/14-dashboard-en.png" width="430" alt="Dashboard" /> |
| **Users** | **Role permissions** |
| <img src="docs/images/15-user-en.png" width="430" alt="Users" /> | <img src="docs/images/16-role-en.png" width="430" alt="Role permissions" /> |
| **Settings (typed controls)** | **Dictionaries** |
| <img src="docs/images/17-config-en.png" width="430" alt="Settings" /> | <img src="docs/images/18-dict-en.png" width="430" alt="Dictionaries" /> |

<details>
<summary>More screenshots (code generator / server monitor / jobs / file center / dark theme)</summary>

| Code generator | Server monitor |
|:---:|:---:|
| <img src="docs/images/19-gen-en.png" width="430" alt="Code generator" /> | <img src="docs/images/20-server-en.png" width="430" alt="Server monitor" /> |
| **Scheduled jobs** | **File center** |
| <img src="docs/images/21-job-en.png" width="430" alt="Scheduled jobs" /> | <img src="docs/images/22-file-en.png" width="430" alt="File center" /> |
| **Dark theme** | **Theme drawer** |
| <img src="docs/images/23-dashboard-dark-en.png" width="430" alt="Dark theme" /> | <img src="docs/images/24-theme-drawer-en.png" width="430" alt="Theme drawer" /> |

</details>

## Tech stack

| Layer | Choice |
|---|---|
| Runtime | JDK 8 / 11 / 17 (compiled with `release=8`, one jar for all three) |
| Backend | Spring Boot 2.7.18 · Spring MVC · Spring Validation |
| Auth | Sa-Token 1.37 (dual account realms with separate tokens) |
| Persistence | MyBatis-Plus 3.5.3.2 · HikariCP · Flyway 7.15 |
| Cache | Caffeine by default, Redis optional (`lx.redis.enabled`) |
| API docs | SpringDoc 1.7 + Knife4j 4.4 |
| Utilities | Hutool 5.8 · Lombok · Velocity 2.3 (codegen templates) · Thumbnailator 0.4.8 |
| Frontend | Vue 3.5 · Vite 5 · Element Plus 2.8 · Pinia 2 · Vue Router 4 · axios |
| Portal / mobile | Nuxt 3.21 · Vue 3.5 · Nitro 2 (SSR, plain CSS); mobile H5 on Vue 3.5 + Vite 5 with hash routing |
| Database | MySQL 5.7 / 8.0 (primary) · PostgreSQL 16 (full migration set, verified) · DM8 (scripts and adapter ready, not verified on a real instance) · KingbaseES (not started) |

All versions are pinned in [`lx-dependencies/pom.xml`](lx-dependencies/pom.xml); the per-dependency ledger is in [docs/22-dependencies.md](docs/22-dependencies.md).

## Quick start

**Requirements**: JDK 8+, Maven 3.6+, Node 18+ (admin / portal / mobile), MySQL 5.7 or 8.0. For PostgreSQL 16 only three environment variables change (see Configuration).

```bash
# 1. Create the database and user (replace CHANGE_ME in init-db.sql first)
mysql -uroot -p < deploy/sql/init-db.sql

# 2. Build and run the backend
mvn -DskipTests package
DB_PORT=3306 DB_PASSWORD=<your-password> java -jar lx-boot/target/lingxiao.jar

# 3. Run the admin frontend (second terminal)
cd lx-ui-admin
npm ci
npm run dev

# 4. Run the content portal (optional, from the repo root in another terminal)
cd lx-ui-portal
npm ci
npm run dev

# 5. Run the mobile H5 app (optional, another terminal)
cd lx-ui-mobile
npm install
npm run dev
```

Open <http://127.0.0.1:5173> and sign in with `admin / admin123`. Flyway creates the business tables on first startup.

The portal runs at <http://127.0.0.1:3000> and shows published content only. The default site key is `main`;
create a site with the same `siteKey` under CMS → Sites in the admin and publish an article.
The portal's Nitro server proxies `/api/**` to `NUXT_BACKEND_BASE` (default `http://127.0.0.1:8080`).

> On Windows PowerShell, set environment variables with `$env:DB_PORT="3306"`.
> To skip incremental migrations and start with the full menu and settings data, import the
> snapshot [`deploy/sql/lingxiao-1.4.0.sql`](deploy/sql/lingxiao-1.4.0.sql).

**Deployment**: `deploy/` contains production configuration, Linux/Windows start-stop scripts, a systemd unit, an Nginx example and packaging scripts. See [deploy/README.md](deploy/README.md).

## Configuration

Precedence, highest first: **command line / environment variables → `application*.yml` → runtime settings in the database (`sys_config`)**. Datasource, ports and module switches require a restart; runtime settings apply as soon as they are saved.

### 1. Files and startup

| File | Purpose |
|---|---|
| `lx-boot/src/main/resources/application.yml` | In-jar defaults: port, datasource, module switches, files, CMS scanner, job pool |
| `deploy/config/application-prod.yml` | Production template: everything externalized, graceful shutdown, generator and API docs off, file logging |
| `lx-boot/src/main/resources/application-postgresql.yml` | PostgreSQL template (driver / URL / `lx.db.vendor`) |
| `lx-boot/src/main/resources/application-dm.yml` | DM8 template (`spring.flyway.enabled=false`; schema comes from the full SQL script) |

```bash
java -jar lingxiao.jar                                      # defaults (MySQL)
java -jar lingxiao.jar --spring.profiles.active=prod         # loads external config/application-prod.yml
java -jar lingxiao.jar --spring.profiles.active=postgresql   # PostgreSQL template

# PostgreSQL via the prod template
DB_DRIVER=org.postgresql.Driver \
DB_URL='jdbc:postgresql://127.0.0.1:5432/lingxiao?stringtype=unspecified' \
DB_VENDOR=postgresql \
DB_PASSWORD=<password> \
java -jar lingxiao.jar --spring.profiles.active=prod
```

- An external `config/` directory wins over the same file inside the jar; command-line arguments win over everything (`--server.port=9090`).
- Migration directories are selected per vendor: MySQL uses `db/migration/<module>/`, PostgreSQL `db/migration-postgresql/<module>/`, DM8 `db/migration-dm/<module>/`. They are never mixed.
- Existing MySQL databases keep their history in `flyway_schema_history`; PostgreSQL and DM8 use their own history tables.

### 2. Environment variables

**Backend: datasource and runtime**

| Variable | Default | Notes |
|---|---|---|
| `DB_HOST` / `DB_PORT` | `127.0.0.1` / `3307` | Set `3306` for a standard MySQL install (the prod template defaults to 3306) |
| `DB_NAME` / `DB_USER` | `lingxiao` / `lingxiao` | Database name and user |
| `DB_PASSWORD` | dev default | Required in production; the prod template has no default |
| `DB_DRIVER` | `com.mysql.cj.jdbc.Driver` | `org.postgresql.Driver` for PostgreSQL, `dm.jdbc.driver.DmDriver` for DM8 |
| `DB_URL` | assembled from host / port / name | Production only; give the full JDBC URL (PostgreSQL needs `stringtype=unspecified`) |
| `DB_VENDOR` | empty | Empty = detect from JDBC metadata (`mysql` / `postgresql` / `dm` / `kingbase`); startup fails rather than guessing |
| `DB_POOL_SIZE` / `DB_MIN_IDLE` | `20` / `5` | Connection pool limits in the prod template |
| `REDIS_HOST` / `REDIS_PORT` / `REDIS_PASSWORD` / `REDIS_DB` | `127.0.0.1` / `6379` / empty / `0` | Used only when `lx.redis.enabled=true` |
| `LX_REDIS_ENABLED` | `false` | Redis master switch: sessions and captchas in Redis (multi-instance) |
| `SERVER_PORT` | `8080` | Backend port |
| `LX_CAPTCHA_ENABLED` | `true` | Captcha master switch shared by admin and members |
| `LX_APP_NAME` / `LX_APP_NAME_EN` / `LX_APP_VERSION` | from `application.yml` | Rebrand without rebuilding the frontend |
| `LX_FILE_PATH` | `./data/upload` | Local storage directory (prod) |
| `LX_LOG_FILE` | `./logs/lingxiao.log` | Log file (prod) |

**Content portal (Nuxt)**

| Variable | Default | Notes |
|---|---|---|
| `NUXT_BACKEND_BASE` | `http://127.0.0.1:8080` | Nitro proxies `/api/**` here; browsers never call the backend directly |
| `NUXT_PUBLIC_SITE_KEY` | `main` | Default site key; must match the CMS site `siteKey` |
| `NUXT_PUBLIC_SITE_URL` | `http://127.0.0.1:3000` | Absolute site URL for canonical / og:url / sitemap |
| `NUXT_PUBLIC_PAGE_SIZE` | `9` | List page size (API caps it at 50) |
| `PORT` | `3000` | Portal process port |

**Mobile H5 (Vite)**

| Variable | Default | Notes |
|---|---|---|
| `VITE_API_BASE` | empty | Empty = same-origin `/api/**`; set only when the API lives on another domain |

### 3. Module switches

Disabled means **no beans, endpoints return 404, that module's migrations do not run, menus are not published and frontend routes are hidden** — not "returns an empty list".

| Key | Default | Effect when disabled |
|---|---|---|
| `lx.module.modules.job.enabled` | `true` | Job endpoints 404, menu falls back to a placeholder; existing jobs and logs stay |
| `lx.module.modules.generator.enabled` | `true` (prod `false`) | `/api/admin/tool/gen/**` 404 |
| `lx.module.modules.cms.enabled` | `true` | CMS admin and `/api/portal/cms/**` 404, `cms_*` not migrated |
| `lx.module.modules.member.enabled` | `true` | `/api/app/**` and `/api/admin/member/**` 404, `mem_*` not migrated |
| `lx.module.modules.workflow.enabled` | `false` | Workflow endpoints 404, no Flowable engine, no `ACT_*` / `wf_*` tables |
| `lx.module.i18n.enabled` | `true` | i18n endpoints 404, `i18n_*` not migrated, messages fall back to resource bundles |
| `lx.module.modules.demo.enabled` | `false` | Demo module not wired (used to prove the disabled state) |

`system` and `file` are mandatory and have no switch.

> Two levels are easy to confuse: `lx.module.modules.member.enabled` is the **module switch** (404, no migrations). The runtime setting `mem.enabled` is the **functional switch** (endpoints still exist and return error 1003 "member features disabled"). Comment and message switches behave the same way.

### 4. Infrastructure settings

These change process behaviour and live in `application.yml`, not in `sys_config`.

| Key | Default | Notes |
|---|---|---|
| `lx.db.vendor` | empty | Empty = auto-detect; MySQL usually needs nothing, set it explicitly behind proxies |
| `lx.redis.enabled` | `false` | `true` = Sa-Token sessions and captchas in Redis for multi-instance; requires a restart |
| `lx.captcha.enabled` | `true` | Captcha master switch; keep it on in production |
| `lx.file.storage` | `local` | Local disk today; object storage plugs into `StorageService` |
| `lx.file.local-path` | `./data/upload` | Storage root, resolved against the working directory |
| `lx.file.max-size-mb` | `10` | Per-file limit; runtime `sys.file.uploadMaxMb` takes precedence |
| `lx.file.thumb-size` / `lx.file.medium-size` | `160` / `800` | Longest edge of image variants (px) |
| `lx.file.max-pixels` | `20000000` | Above this only width/height are stored, no variants (decompression-bomb guard) |
| `lx.cms.schedule-scan-interval-ms` | `30000` | Scheduled-publish scan interval |
| `lx.cms.schedule-scan-initial-delay-ms` | `15000` | Delay before the first scan |
| `lx.cms.schedule-batch-size` | `200` | Articles published per scan round |
| `lx.cms.version-keep` | `30` | Historical versions kept per article |
| `lx.job.pool-size` | `4` | Scheduler pool size |
| `lx.job.lock-timeout-seconds` | `600` | Cluster lock timeout; must exceed the longest job |
| `lx.job.shutdown-wait-seconds` | `10` | Grace period for running jobs on shutdown |
| `sa-token.timeout` | `43200` | Admin token lifetime in seconds (12 hours) |
| `spring.servlet.multipart.max-file-size` / `max-request-size` | `10MB` / `20MB` | Per-file / per-request upload limits |
| `springdoc.api-docs.enabled` / `springdoc.swagger-ui.enabled` | `true` | Turn off in production (the prod template does) |
| `knife4j.production` | `false` | `true` hides `/doc.html` |

### 5. Runtime settings (Admin → System → Settings)

38 entries stored in `sys_config`; saving takes effect immediately with no restart. Each has a typed control (switch / select / number), and invalid values are rejected by the form.

**Admin account and security**

| Key | Default | Notes |
|---|---|---|
| `sys.account.captchaEnabled` | `true` | Verify a captcha on admin sign-in |
| `sys.account.maxRetryCount` | `5` | Failed attempts before the account is locked |
| `sys.account.lockMinutes` | `10` | Lock duration in minutes |
| `sys.account.passwordPolicy` | `basic` | `off` / `basic` (8+ chars, letters and digits) / `strong` (10+ chars with case and symbols) |
| `sys.account.multiDeviceLogin` | `false` | `false` = a new sign-in kicks the old session; `true` = multiple sessions |

**Logs, files and tooling**

| Key | Default | Notes |
|---|---|---|
| `sys.log.keepDays` | `180` | Operation / login log retention (days) |
| `sys.file.uploadMaxMb` | `10` | Upload limit (MB) |
| `sys.job.logKeepDays` | `30` | Job execution log retention (days) |
| `sys.editor.type` | `wangeditor-next` | Rich-text engine: `wangeditor-next` / `ueditor-plus` |
| `sys.gen.author` | `lingxiao` | Author name in generated code |

**Membership switches**

| Key | Default | Notes |
|---|---|---|
| `mem.enabled` | `true` | Membership master switch; when off the portal hides member entries and APIs return 1003 |
| `mem.comment.enabled` | `true` | Portal comments; when off the comment area degrades and posting returns 1003 |
| `mem.message.enabled` | `true` | In-app messages; when off the API returns 1003 and the header badge disappears |

<details>
<summary>Member security, registration and third-party login (21 entries)</summary>

**Member account security**

| Key | Default | Notes |
|---|---|---|
| `mem.security.captchaEnabled` | `true` | Captcha on member register / sign-in / reset (still bound by `lx.captcha.enabled`) |
| `mem.security.passwordPolicy` | `basic` | Member password policy, same values as admin |
| `mem.security.captchaMaxAttempts` | `3` | Attempts allowed per captcha |
| `mem.account.maxRetryCount` | `5` | Failed sign-ins before lock |
| `mem.account.lockMinutes` | `10` | Lock duration (minutes) |
| `mem.account.multiDeviceLogin` | `false` | Allow multiple member sessions |
| `mem.account.loginRateLimitCount` | `30` | Sign-in rate limit: max attempts per window |
| `mem.account.loginRateLimitMinutes` | `10` | Sign-in rate-limit window (minutes) |

**Registration and password reset**

| Key | Default | Notes |
|---|---|---|
| `mem.register.mobileRequired` | `false` | Require a mobile number on registration |
| `mem.register.emailRequired` | `false` | Require an email on registration |
| `mem.register.resetCodeExpireMinutes` | `10` | Reset code lifetime |
| `mem.register.rateLimitCount` | `5` | Registration attempts per window |
| `mem.register.rateLimitMinutes` | `10` | Registration rate-limit window |
| `mem.register.resetRateLimitCount` | `5` | Reset attempts per window |
| `mem.register.resetRateLimitMinutes` | `10` | Reset rate-limit window |

**Phone / email change**

| Key | Default | Notes |
|---|---|---|
| `mem.account.contactCodeExpireMinutes` | `10` | Change code lifetime |
| `mem.account.contactRateLimitCount` | `5` | Change attempts per window |
| `mem.account.contactRateLimitMinutes` | `10` | Change rate-limit window |

**Third-party login**

| Key | Default | Notes |
|---|---|---|
| `mem.oauth.enabled` | `false` | Master switch; when off the portal hides all provider buttons |
| `mem.oauth.autoRegister` | `true` | Create a member account on first third-party sign-in |
| `mem.oauth.portalBaseUrl` | `http://127.0.0.1:3000` | Portal URL to return to after the callback; use the real domain in production |

</details>

**Portal language addressing (localization module)**

| Key | Default | Notes |
|---|---|---|
| `portal.i18n.mode` | `path` | `path` = `/en/article/1`; `query` = `?lang=en`; `cookie` = cookie only |
| `portal.i18n.defaultLang` | `zh-CN` | Default language; set `en-US` for an English site |
| `portal.i18n.defaultLangInPath` | `false` | `false` = default language without prefix; `true` = force `/zh-cn/...` |
| `portal.i18n.langs` | `zh-CN,en-US` | Languages exposed by the portal; anything else is 404 |

> Third-party providers and credentials live under Member → Channels, not in `sys_config`. SMS / email channels are switched there too (`dev` logs only, `prod` uses the implementation supplied by the deployment).

### 6. Production checklist

- Start with `--spring.profiles.active=prod` and set `DB_PASSWORD` explicitly; the prod template ships no default password.
- The generator, API docs and SQL logging are off in the prod template; turn them back on only while debugging.
- Workflow is off by default. Set `lx.module.modules.workflow.enabled=true` when needed and make sure the database user may create tables (`ACT_*` is created by the engine).
- For multiple instances enable `lx.redis.enabled`, otherwise sessions are local to one node.
- Back up the database before upgrading; do not edit `sys_config` or `flyway_schema_history` by hand.

## Project layout

```text
lingxiao/
├─ lx-dependencies/          # BOM: the single source of dependency versions
├─ lx-common/                # Contracts and utilities, no Servlet dependency
│  ├─ lx-common-core         #   R / error codes / service exception / paging
│  ├─ lx-common-mybatis      #   Base entity, field auto-fill, pagination
│  ├─ lx-common-security     #   Sa-Token realms, login context
│  ├─ lx-common-web          #   Global exception handler, Jackson, CORS
│  ├─ lx-common-redis        #   Optional Redis wiring
│  └─ lx-common-log          #   Operation log aspect
├─ lx-framework/             # Auto-configuration, interceptors, module switches
├─ lx-modules/               # Pluggable business modules
│  ├─ lx-module-system       #   Auth / users / roles / menus / dicts / settings / logs
│  ├─ lx-module-file         #   Files and image pipeline
│  ├─ lx-module-job          #   Scheduled jobs (Spring Task + database lock)
│  ├─ lx-module-cms         #   Content management (sites / categories / articles / models / pages / navigation / blocks / templates)
│  ├─ lx-module-member       #   Membership (accounts / security / interactions / comments / third-party login / channels)
│  ├─ lx-module-i18n         #   Localization (database language packs / translation workbench / publish and rollback)
│  ├─ lx-module-workflow     #   Workflow (Flowable: process definitions / tasks / approve and reject / withdraw)
│  ├─ lx-module-generator    #   Code generator (dev only, can be disabled in prod)
│  └─ lx-module-demo         #   Proves the module switch (disabled by default)
├─ lx-api/lx-admin-api/      # DTOs and contracts for /api/admin
├─ lx-boot/                  # Application entry, config, packaging
├─ lx-ui-admin/              # Vue 3 + Element Plus admin UI
├─ lx-ui-portal/             # Nuxt 3 content portal (SSR, read-only portal API + member API)
├─ lx-ui-mobile/             # Mobile H5 (Vue 3 + Vite: sign-in / tasks / start / submitted / completed / detail)
├─ deploy/                   # SQL, start-stop scripts, Nginx, release packaging
├─ tools/sql-convert/        # MySQL → PostgreSQL / DM8 migration converters
└─ docs/                     # Design documents and build log
```

> New to the codebase? Start with [`AGENTS.md`](AGENTS.md): what to read first, hard constraints, ID ranges and the pre-delivery checklist.

## API surface

```text
/api/admin/auth/**                      captcha / login / logout / current user / menu tree / change password
/api/admin/system/user|role|menu|dept|post|dict|config|notice
                                        CRUD, authorization, password reset
/api/admin/system/oper-log|login-log    operation and login logs
/api/admin/monitor/online|server|cache  online users / server metrics / cache stats
/api/admin/monitor/job/**               scheduled jobs and execution logs
/api/admin/cms/**                        sites / categories / articles / tags / models / pages / navigation / blocks / banners / templates
/api/portal/cms/**                      public read-only portal API (sites / categories / articles / tags / pages / navigation / blocks / search / preview)
/api/admin/member/**                    members / message channels / comment review / third-party login / in-app messages (v1.2 module)
/api/app/**                             member registration / sign-in / reset / profile (avatar upload / sessions) / favorites / likes / comments / third-party login / messages
/api/admin/i18n/**                      languages / translations / language packs (v1.4 module)
/api/portal/i18n/**                     public language packs and portal language addressing
/api/admin/workflow/**                  process definitions / forms / tasks / completed / instances / messages / reminders / delegation (v1.5 module)
/api/admin/tool/gen/**                  code generation
/api/admin/file/**                      upload / dedup / list / rename / download
/api/file/{fileId}                      public access (?size=thumb|medium)
/doc.html                               Knife4j API documentation
```

Responses are uniform `{ code, msg, data }`: `0` success, `1xxx` general and validation, `2xxx` auth and account, `3xxx` files, `9xxx` internal errors. Tokens travel in the `lx-platform-token` header.

## Documentation

| Document | Contents |
|---|---|
| [17-v1-plan.md](docs/17-v1-plan.md) | v1.0 baseline: scope, schema, milestones |
| [01-architecture.md](docs/01-architecture.md) | Architecture and technology choices |
| [04-permission.md](docs/04-permission.md) | Dual permission realms and data scopes |
| [06-modularity.md](docs/06-modularity.md) | Three-layer module switches and SPI |
| [14-multi-database.md](docs/14-multi-database.md) | Multi-database compatibility roadmap |
| [20-cms-embed-plan.md](docs/20-cms-embed-plan.md) | CMS embedding: boundaries, contracts, implementation |
| [21-build-log.md](docs/21-build-log.md) | Build log: decisions, verification and pitfalls per round |
| [22-dependencies.md](docs/22-dependencies.md) | Dependency ledger: versions, purpose, upgrade rules |
| [26-testing-ci.md](docs/26-testing-ci.md) | Test coverage and CI matrix |
| [27-github-onboarding.md](docs/27-github-onboarding.md) | Moving to a new machine: database, startup, troubleshooting |
| [28-third-party-login.md](docs/28-third-party-login.md) | Third-party login groundwork: bindings, avatars, boundaries |
| [29-portal-api.md](docs/29-portal-api.md) | CMS portal API contract: endpoints, params, visibility, fields, caching |
| [30-member-embed-plan.md](docs/30-member-embed-plan.md) | Membership embedding: isolated accounts, registration, security, channels |
| [31-portal-frontend.md](docs/31-portal-frontend.md) | Portal frontend: pages, proxy, SEO, acceptance and pitfalls |
| [15-i18n.md](docs/15-i18n.md) / [23-i18n-plan.md](docs/23-i18n-plan.md) | Localization design and rollout: database language packs, translation workbench, content translation |
| [AGENTS.md](AGENTS.md) | Repository conventions: what to read first, hard constraints, ID ranges, pre-delivery checklist |

## Roadmap

| Version | Scope | Status |
|---|---|---|
| v1.0 | Admin foundation: permissions, files, jobs, monitoring, generator, deployment | ✅ Done |
| v1.1 | i18n L1 (bilingual UI), CMS module (admin flows, portal API, media picker) | ✅ Done |
| v1.2 | Membership (accounts, profile, security, message channels, favorites, likes, comments with review, third-party login, in-app messages) | ✅ Done |
| v1.3 | Nuxt 3 content portal (home / category / detail / search / member center / SEO) plus delivery scripts and CI coverage | ✅ Done |
| v1.4 | Internationalization and approvals: database language packs, CMS templates, workflow (Flowable), mobile H5 | ✅ Done |
| v1.5 | Multi-database: dialect layer, dialect-free business SQL, PostgreSQL 16 migrations and verification | ✅ Done |
| — | DM8: migration scripts and adapter delivered, not verified on a real instance | Paused |
| v2.0 | SaaS multi-tenancy | Planned |

> Current progress, open items and the next step live in [docs/13-roadmap.md](docs/13-roadmap.md) §12 (Chinese).

## Contributing

Issues and pull requests are welcome. Read [`AGENTS.md`](AGENTS.md) first, then make sure both pass:

```bash
mvn -B -ntp test                            # unit tests need no MySQL / Redis
cd lx-ui-admin && npm run build             # admin frontend build
node scripts/check-i18n-keys.mjs            # zh-CN and en-US key sets match
cd ../lx-ui-portal && npm run build         # when the portal changed
```

Style follows the existing modules: Java with 4-space indentation and Javadoc on classes and public methods; frontend with 2 spaces, Composition API and `<script setup>`; every module directory carries a `README.md` describing its boundary.

## Acknowledgements

- [RuoYi](https://gitee.com/y_project/RuoYi-Vue) — the starting point for the admin model and engineering habits
- [Spring Boot](https://spring.io/projects/spring-boot) · [MyBatis-Plus](https://baomidou.com) · [Sa-Token](https://sa-token.cc) · [Hutool](https://hutool.cn)
- [Vue](https://vuejs.org) · [Element Plus](https://element-plus.org) · [Vite](https://vitejs.dev) · [Pinia](https://pinia.vuejs.org)
- [Knife4j](https://doc.xiaominfo.com) · [wangEditor](https://www.wangeditor.com) · [UEditor Plus](https://open-doc.modstart.com/ueditor-plus/)

## License

[MIT](LICENSE) © 2026 hunterlr. Use, modify, commercialize and redistribute freely; keep the copyright and permission notice in copies.

Third-party dependencies (Maven / npm) keep their own licenses and are not covered by this one.
The MySQL driver `mysql-connector-j` is GPLv2 with the Universal FOSS Exception; it is pulled in as a dependency and is not part of this project's code.

---

<div align="center">

If this project helps you, a ⭐ star is appreciated.

</div>
