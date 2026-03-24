# Tests

Test results and coverage for each model.
Last full build: `dbt build` — **73/73 PASS** (1 hook + 22 models + 50 data tests)
Date: 2026-03-24

---

## Test Inventory by Layer

### Staging (8 tests)

| Test | Model | Column | Result |
|------|-------|--------|--------|
| `not_null` | stg_erp__item | item_code | ✅ PASS |
| `unique` | stg_erp__item | item_code | ✅ PASS |
| `not_null` | stg_erp__item | item_description | ✅ PASS |
| `not_null` | stg_erp__item | family_code | ✅ PASS |
| `not_null` | stg_erp__item | inventory_group_code | ✅ PASS |
| `not_null` | stg_erp__familia | family_code | ✅ PASS |
| `unique` | stg_erp__familia | family_code | ✅ PASS |
| `not_null` | stg_erp__familia | family_description | ✅ PASS |
| `not_null` | stg_erp__class_item_ref | item_code | ✅ PASS |

> **Note:** stg_erp__class_item_ref does not have a unique test on item_code because the same item can have multiple color references (one item → many rows).

### Intermediate (19 tests)

| Test | Model | Column | Result |
|------|-------|--------|--------|
| `not_null` | int_item__ncm_conflicts | issue_id | ✅ PASS |
| `not_null` | int_item__ncm_conflicts | item_code | ✅ PASS |
| `not_null` | int_item__fixed_assets | item_code | ✅ PASS |
| `not_null` | int_item__truncated_codes | item_code | ✅ PASS |
| `not_null` | int_item__exact_duplicates | item_code | ✅ PASS |
| `not_null` | int_item__wrong_group | item_code | ✅ PASS |
| `not_null` | int_item__canteen_items | item_code | ✅ PASS |
| `not_null` | int_item__construction_items | item_code | ✅ PASS |
| `not_null` | int_familia__fragmented | family_code | ✅ PASS |
| `not_null` | int_item__wrong_family | item_code | ✅ PASS |
| `not_null` | int_item__roman_series | item_code | ✅ PASS |
| `not_null` | int_item__code_prefix_mismatch | item_code | ✅ PASS |
| `not_null` | int_item__cross_group_duplicates | item_code | ✅ PASS |
| `not_null` | int_item__ge50_classification | item_code | ✅ PASS |
| `not_null` | int_item__missing_color_ref | item_code | ✅ PASS |
| `not_null` | int_item__description_field_usage | item_code | ✅ PASS |

> **Note:** Intermediate models use `not_null` only (no `unique` on item_code) because several models intentionally produce multiple rows per item (e.g. int_item__truncated_codes produces 2 rows per code pair — one 'truncated' and one 'canonical').

### Marts (23 tests)

| Test | Model | Column | Result |
|------|-------|--------|--------|
| `not_null` | mart_audit__data_quality_issues | issue_id | ✅ PASS |
| `not_null` | mart_audit__data_quality_issues | item_code | ✅ PASS |
| `not_null` | mart_audit__data_quality_issues | item_description | ✅ PASS |
| `not_null` | mart_audit__data_quality_issues | severity | ✅ PASS |
| `accepted_values` | mart_audit__data_quality_issues | issue_id | ✅ PASS |
| `accepted_values` | mart_audit__data_quality_issues | severity | ✅ PASS |
| `unique` | mart_audit__dq_summary | issue_id | ✅ PASS |
| `not_null` | mart_audit__dq_summary | issue_id | ✅ PASS |
| `not_null` | mart_audit__dq_summary | affected_items | ✅ PASS |
| `not_null` | mart_audit__dq_summary | recommended_execution_order | ✅ PASS |
| `unique` | mart_catalog__items_clean | item_code | ✅ PASS |
| `not_null` | mart_catalog__items_clean | item_code | ✅ PASS |
| `not_null` | mart_catalog__items_clean | item_description | ✅ PASS |
| `not_null` | mart_catalog__items_clean | inventory_group_code | ✅ PASS |
| `not_null` | mart_catalog__items_clean | family_code | ✅ PASS |
| `not_null` | mart_catalog__items_clean | is_active | ✅ PASS |
| `not_null` | mart_catalog__items_clean | flag_exact_duplicate | ✅ PASS |
| `not_null` | mart_catalog__items_clean | flag_ncm_conflict | ✅ PASS |
| `not_null` | mart_catalog__items_clean | flag_wrong_family | ✅ PASS |
| `unique` | mart_catalog__families_clean | family_code | ✅ PASS |
| `not_null` | mart_catalog__families_clean | family_code | ✅ PASS |
| `not_null` | mart_catalog__families_clean | family_description | ✅ PASS |
| `not_null` | mart_catalog__families_clean | total_items | ✅ PASS |
| `not_null` | mart_catalog__families_clean | is_canonical | ✅ PASS |
| `not_null` | mart_catalog__families_clean | flag_fragmented_family | ✅ PASS |

---

## Test Counts Summary

| Layer | Total Tests | Passing | Failing |
|-------|------------|---------|---------|
| Staging | 9 | 9 | 0 |
| Intermediate | 16 | 16 | 0 |
| Marts | 25 | 25 | 0 |
| **Total** | **50** | **50** | **0** |

---

## Test Failures and Resolutions

### FAIL-001: unique_mart_audit__dq_summary_issue_id
- **Model:** mart_audit__dq_summary
- **Test:** `unique(issue_id)`
- **Error:** Found duplicate issue_id rows for CLEAN-003
- **Root cause:** `mart_audit__data_quality_issues` assigns `issue_type` = 'truncated (5-digit)' and 'canonical (6-digit)' for CLEAN-003 rows. The original `issue_counts` CTE in `mart_audit__dq_summary` grouped by `issue_id, issue_type`, causing a JOIN fanout that produced 2 rows for CLEAN-003 in the summary.
- **Fix:** Changed the `issue_counts` CTE to `GROUP BY issue_id` only — discarding `issue_type` at this aggregation step. The static metadata table already has the correct single description per CLEAN-xxx.
- **Post-mortem:** When an upstream model has multiple `issue_type` sub-labels per `issue_id`, any downstream aggregation must collapse on `issue_id` alone if the target grain is one-row-per-issue. Always verify the join fanout before writing a `unique` test.
- **Status:** ✅ resolved

### FAIL-002: DuckDB ATTACH bug breaking all mart materializations
- **Models:** All 4 mart models (tables)
- **Error:** `Parser Error: zero-length delimited identifier at or near """""` on all table-materialized models
- **Root cause:** DuckDB v1.5.1 + `ATTACH ... TYPE SQLITE` corrupts the block-comment parser for subsequent connections. dbt injects `/* {"profile_name": "medtextil"} */` as a header comment — this JSON block comment fails to parse after an ATTACH call.
- **Fix:** Removed `attach:` from `profiles.yml`. Created `macros/create_source_views.sql` with macro `create_sqlite_source_views()` that uses `sqlite_scan()` instead of ATTACH. Called via `on-run-start` hook in `dbt_project.yml`.
- **Post-mortem:** Never use `ATTACH TYPE SQLITE` with dbt-duckdb; always use `sqlite_scan()` views via `on-run-start`. This is a known DuckDB 1.5.x issue.
- **Status:** ✅ resolved

### FAIL-003: `INTERNAL Error: Attempted to access index 0` on ephemeral intermediates
- **Models:** All intermediate models
- **Error:** `INTERNAL Error: Attempted to access index 0 within vector of size 0` during DuckDB CTEInlining optimizer
- **Root cause:** `+materialized: ephemeral` in `dbt_project.yml` for the intermediate layer caused dbt to inline intermediate models as CTEs. DuckDB's CTE inlining optimizer crashes when inlining SQLite-backed source chains.
- **Fix:** Changed `intermediate: +materialized: ephemeral` to `intermediate: +materialized: view` in `dbt_project.yml`.
- **Post-mortem:** With a SQLite-backed source chain, always materialize intermediate models as `view` (not `ephemeral`) to avoid DuckDB CTE optimizer bugs.
- **Status:** ✅ resolved

### FAIL-004: `obsolescence_flag` column not found in int_item__wrong_group
- **Model:** mart_audit__data_quality_issues (during `dbt run`)
- **Error:** Column `obsolescence_flag` referenced in the UNION ALL branch for CLEAN-005 but not selected in `int_item__wrong_group.sql`
- **Fix:** Added `obsolescence_flag` to the SELECT in `int_item__wrong_group.sql`
- **Post-mortem:** When writing UNION ALL aggregation marts, verify all columns exist in each upstream model before running. Use `dbt compile` first.
- **Status:** ✅ resolved

### FAIL-005: Non-ASCII characters in SQL files
- **Models:** Multiple intermediate and mart models
- **Error:** Various DuckDB parser failures (garbled tokens, unexpected characters)
- **Root cause:** SQL files contained non-ASCII characters copied from the roadmap: em-dash (`—`), right arrow (`→`), not-equal (`≠`), ellipsis (`…`), and emoji (`🔴 ⚠️`). DuckDB parser fails on non-ASCII bytes in SQL source.
- **Fix:** Ran a Python script to replace all non-ASCII characters with ASCII equivalents across all `.sql` files in `/home/maestro/medtextil/models/`.
- **Post-mortem:** Never paste non-ASCII characters into SQL files for a DuckDB backend. All comments must use ASCII-only punctuation.
- **Status:** ✅ resolved
