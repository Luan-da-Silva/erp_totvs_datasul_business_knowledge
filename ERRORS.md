# Errors

Build/test failures with post-mortems.
Project: MEDTEXTIL IMPORTACAO — dbt Data Quality Pipeline

---

## ERR-001: unique_mart_audit__dq_summary_issue_id — CLEAN-003 fanout
- **Model:** mart_audit__dq_summary
- **Test:** `unique(issue_id)`
- **Error:** `unique` test found duplicate issue_id='CLEAN-003' rows in dq_summary
- **Root cause:** `int_item__truncated_codes` assigns two `issue_type` sub-labels per pair: 'truncated (5-digit)' and 'canonical (6-digit)'. The `issue_counts` CTE originally grouped by `(issue_id, issue_type)`, which when joined with the static metadata table produced 2 rows for CLEAN-003 (one per sub-type), violating the one-row-per-issue grain of the summary.
- **Fix:** Changed `issue_counts` CTE in `mart_audit__dq_summary.sql` to `GROUP BY issue_id` only — collapsing the two sub-type rows into a single aggregate count per issue.
- **Post-mortem:** When building summary tables that consume upstream models with sub-type labels per issue_id, always aggregate on the grain of the target table (issue_id) rather than the grain of the source. Verify by running `SELECT issue_id, COUNT(*) FROM mart_audit__data_quality_issues GROUP BY issue_id` before writing the unique test.
- **Resolved:** 2026-03-24

---

## ERR-002: DuckDB ATTACH bug — Parser Error on all mart models
- **Models:** All 4 mart models (mart_audit__data_quality_issues, mart_audit__dq_summary, mart_catalog__items_clean, mart_catalog__families_clean)
- **Error:** `Parser Error: zero-length delimited identifier at or near """"` on every `CREATE TABLE AS SELECT` statement
- **Root cause:** DuckDB v1.5.1 + sqlite_scanner `ATTACH '/path/to/db.sqlite' AS sqlite_db (TYPE SQLITE)` corrupts the internal block-comment lexer state. dbt injects a `/* {"profile_name": "medtextil"} */` JSON header comment before every model query. After ATTACH, DuckDB fails to parse the `{"key": "value"}` content inside block comments. Confirmed by Python reproduction: `con.execute("ATTACH ... TYPE SQLITE")` then `con.execute("/* {'k': 'v'} */ SELECT 1")` fails; the same SELECT without prior ATTACH succeeds.
- **Fix:**
  1. Removed the `attach:` configuration block from `~/.dbt/profiles.yml`.
  2. Created `macros/create_source_views.sql` with macro `create_sqlite_source_views()` that creates 14 views using `sqlite_scan()` — one per source SQLite table.
  3. Added `on-run-start: - "{{ create_sqlite_source_views() }}"` to `dbt_project.yml`.
  4. Updated `models/staging/_stg__sources.yml` to point to `database: medtextil, schema: main` (the DuckDB main schema where views are created).
- **Post-mortem:** Never use `ATTACH TYPE SQLITE` with dbt-duckdb. The `sqlite_scan()` function-based view approach is the correct workaround for any DuckDB 1.5.x release. This affects all models that use `CREATE TABLE AS SELECT`, which is the dbt `table` materialization — staging views are unaffected because they don't go through `CREATE TABLE`.
- **Resolved:** 2026-03-24

---

## ERR-003: INTERNAL Error on ephemeral intermediate models
- **Models:** All 15 intermediate models (during mart `dbt run`)
- **Error:** `INTERNAL Error: Attempted to access index 0 within vector of size 0` (DuckDB CTEInlining optimizer)
- **Root cause:** `dbt_project.yml` had `intermediate: +materialized: ephemeral`. dbt compiles ephemeral models by inlining them as CTEs into the downstream query. DuckDB's `CTEInlining` optimizer crashes when processing a deeply nested CTE chain backed by `sqlite_scan()` views. The crash occurs inside DuckDB's optimizer, not in the SQL logic itself.
- **Fix:** Changed `intermediate: +materialized: ephemeral` to `intermediate: +materialized: view` in `dbt_project.yml`. Views break the CTE chain — each intermediate model materializes as a separate DuckDB view, preventing the optimizer from inlining the full chain.
- **Post-mortem:** With a SQLite `sqlite_scan()` source chain, use `view` (not `ephemeral`) for intermediate models. The `ephemeral` materialization is incompatible with DuckDB's CTE optimizer on deep source chains. This is a known DuckDB 1.5.x limitation.
- **Resolved:** 2026-03-24

---

## ERR-004: `obsolescence_flag` column not found in int_item__wrong_group
- **Model:** mart_audit__data_quality_issues (during `dbt run`)
- **Error:** `Binder Error: Referenced column "obsolescence_flag" not found in FROM clause`
- **Root cause:** The UNION ALL branch for CLEAN-005 in `mart_audit__data_quality_issues.sql` referenced `obsolescence_flag` from `int_item__wrong_group`, but that column was missing from the SELECT list in `int_item__wrong_group.sql`. The mart's UNION ALL assumed all intermediate models exposed `obsolescence_flag` (as most do), but CLEAN-005's model was written without it.
- **Fix:** Added `obsolescence_flag` to the SELECT in `int_item__wrong_group.sql`.
- **Post-mortem:** When writing a UNION ALL aggregation mart, run `dbt compile --select mart_audit__data_quality_issues` first to verify column resolution across all branches before executing. Alternatively, write a column checklist for the UNION ALL schema before implementing each intermediate model.
- **Resolved:** 2026-03-24

---

## ERR-005: Non-ASCII characters in SQL files causing DuckDB parse failures
- **Models:** Multiple intermediate and mart models
- **Error:** Various DuckDB parser failures: garbled token errors, unexpected character errors, `Parser Error` at positions corresponding to non-ASCII bytes
- **Root cause:** Several SQL model files contained non-ASCII characters inadvertently pasted from the Portuguese CLEANING_ROADMAP.md:
  - Em-dash `—` (U+2014) in comments
  - Right arrow `->` rendered as `→` (U+2192)
  - Not-equal symbol `≠` (U+2260)
  - Ellipsis `…` (U+2026)
  - Emoji: `🔴` (U+1F534), `⚠️` (U+26A0 + U+FE0F)
  DuckDB's SQL parser rejects non-ASCII bytes in SQL source text.
- **Fix:** Ran a Python script to scan all `.sql` files under `/home/maestro/medtextil/models/` and replace all non-ASCII characters with ASCII equivalents (em-dash → `--`, arrows → `->`, not-equal → `!=`, ellipsis → `...`, emoji → `[CRITICAL]` / `[WARNING]` labels).
- **Post-mortem:** All SQL comments must use ASCII-only text when targeting DuckDB. Never paste directly from non-ASCII Markdown documents into SQL files. Validate with `grep -P '[\x80-\xFF]' models/**/*.sql` before running.
- **Resolved:** 2026-03-24

---

## ERR-006: `trim(BIGINT)` type error on staging models
- **Models:** stg_erp__item, stg_erp__familia, stg_erp__class_item_ref
- **Error:** `No function matches the given name and argument types 'trim(BIGINT)'` (and similar for other numeric functions)
- **Root cause:** DuckDB's sqlite_scanner infers column types from SQLite column affinities when `sqlite_all_varchar` is not set. Numeric-looking columns are loaded as BIGINT/DOUBLE; `trim()` expects VARCHAR. This caused failures in `WHERE trim("it-codigo") != ''` and all trim() calls on columns DuckDB inferred as numeric.
- **Fix:** Added `settings: sqlite_all_varchar: true` to `profiles.yml`. This forces all SQLite columns to be loaded as VARCHAR, consistent with TOTVS/Datasul's actual storage format.
- **Post-mortem:** Always set `sqlite_all_varchar: true` when connecting dbt-duckdb to any SQLite source. SQLite has flexible typing — the `sqlite_all_varchar` flag is the safe default that avoids all type inference surprises.
- **Resolved:** 2026-03-24

---

## ERR-007: `invalid date field format: "NULL"` on item staging
- **Model:** stg_erp__item
- **Error:** `Invalid Input Error: Could not convert string 'NULL' to DATE`
- **Root cause:** TOTVS/Datasul stores literal string `'NULL'` in date columns (e.g., `data-obsol`, `data-implant`) when there is no date value. When DuckDB attempted to CAST these columns to DATE, it failed on the string `'NULL'`.
- **Fix:** Used `nullif(trim("data-obsol"), 'NULL') as obsolescence_date_raw` to preserve the raw string (since `sqlite_all_varchar=true` is set) — no DATE cast is performed in staging. Downstream models treat these as VARCHAR dates.
- **Post-mortem:** Never cast SQLite date columns directly in staging when using a TOTVS/Datasul source. Use `nullif(..., 'NULL')` to handle literal null strings and keep the raw VARCHAR. Cast to DATE only in intermediate or mart models where a clean value is guaranteed.
- **Resolved:** 2026-03-24
