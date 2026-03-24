# Models

Inventory of dbt models implemented by this agent.
Project: `/home/maestro/medtextil/`
Profile: `medtextil` → DuckDB at `/data/databases/medtextil.duckdb`
Source ERP: SQLite at `/app/databases/dtsulv5.sqlite` (TOTVS/Datasul)

---

## Staging Layer (3 models — materialized: view)

### MOD-001: stg_erp__item
- **File:** `models/staging/stg_erp__item.sql`
- **Source:** `erp.erp_item` (SQLite view `main.erp_item` via `sqlite_scan()`)
- **Materialization:** view
- **Description:** Product/item master catalog. Selects key columns with trim(), explicit NULLIFs for empty date/weight strings, adds `item_code_length` and `item_code_prefix` (first 3 chars) as derived quality-check helpers.
- **Key columns:** `item_code` (PK), `item_description`, `short_description_truncated`, `inventory_group_code`, `family_code`, `ncm_code`, `obsolescence_flag`, `unit_of_measure`, `item_code_length`, `item_code_prefix`
- **Tests:** `not_null(item_code)`, `unique(item_code)`, `not_null(item_description)`, `not_null(family_code)`, `not_null(inventory_group_code)`
- **Roadmap items:** Basis for CLEAN-001 through CLEAN-015
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-002: stg_erp__familia
- **File:** `models/staging/stg_erp__familia.sql`
- **Source:** `erp.erp_familia` (SQLite view `main.erp_familia` via `sqlite_scan()`)
- **Materialization:** view
- **Description:** Product family master (CREPE, MALHA, ALFAIATARIA, etc.). Trims all string columns.
- **Key columns:** `family_code` (PK), `family_description`, `default_ncm_code`, `unit_of_measure`
- **Tests:** `not_null(family_code)`, `unique(family_code)`, `not_null(family_description)`
- **Roadmap items:** Basis for CLEAN-008, CLEAN-009, CLEAN-010
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-003: stg_erp__class_item_ref
- **File:** `models/staging/stg_erp__class_item_ref.sql`
- **Source:** `erp.erp_class_item_ref` (SQLite view `main.erp_class_item_ref` via `sqlite_scan()`)
- **Materialization:** view
- **Description:** Maps items to color/design references. Filters blank `it_codigo`. Used for coverage analysis in CLEAN-014.
- **Key columns:** `item_code` (FK → stg_erp__item), `color_reference_code`, `design_classification_id`
- **Tests:** `not_null(item_code)`
- **Roadmap items:** CLEAN-014
- **Status:** ✅ green
- **Created:** 2026-03-24

---

## Intermediate Layer (15 models — materialized: view)

### MOD-004: int_item__ncm_conflicts
- **File:** `models/intermediate/int_item__ncm_conflicts.sql`
- **Roadmap item:** CLEAN-001
- **Description:** Identifies items sharing the same `item_description` but having different NCM codes — fiscal compliance risk. Produces one row per item in a conflicting group.
- **Key columns:** `item_code`, `item_description`, `ncm_code`, `ncm_codes_in_group`, `ncm_count`, `issue_id`='CLEAN-001', `severity`='critical'
- **Tests:** `not_null(item_code)`, `not_null(issue_id)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-005: int_item__fixed_assets
- **File:** `models/intermediate/int_item__fixed_assets.sql`
- **Roadmap item:** CLEAN-002
- **Description:** Flags items with `inventory_group_code='91'` (vehicles, IT equipment, furniture) wrongly registered in the inventory catalog instead of the fixed-assets module.
- **Key columns:** `item_code`, `item_description`, `family_code`, `inventory_group_code`, `obsolescence_flag`, `issue_id`='CLEAN-002', `severity`='critical', `issue_type`='fixed asset in inventory'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-006: int_item__truncated_codes
- **File:** `models/intermediate/int_item__truncated_codes.sql`
- **Roadmap item:** CLEAN-003
- **Description:** Detects 5-digit ghost codes created by a missing leading zero. Produces two rows per pair: role='truncated (5-digit)' and role='canonical (6-digit)'.
- **Key columns:** `item_code`, `item_description`, `item_code_length`, `paired_code`, `role`, `issue_id`='CLEAN-003', `severity`='critical'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-007: int_item__exact_duplicates
- **File:** `models/intermediate/int_item__exact_duplicates.sql`
- **Roadmap item:** CLEAN-004
- **Description:** Finds items sharing identical `item_description` across multiple `item_code` values (27 groups / 31 excess records).
- **Key columns:** `item_code`, `item_description`, `codes_in_group`, `duplicate_count`, `issue_id`='CLEAN-004', `severity`='critical'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-008: int_item__wrong_group
- **File:** `models/intermediate/int_item__wrong_group.sql`
- **Roadmap item:** CLEAN-005
- **Description:** Fiber/yarn items (prefix 11x / 12x) registered in `ge=60` (finished fabrics) instead of `ge=10`. Triggered by CLEAN-003 ghost code creating wrong group for the 6-digit canonical version.
- **Key columns:** `item_code`, `item_description`, `inventory_group_code`, `family_code`, `obsolescence_flag`, `expected_group`, `issue_id`='CLEAN-005', `severity`='critical'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-009: int_item__canteen_items
- **File:** `models/intermediate/int_item__canteen_items.sql`
- **Roadmap item:** CLEAN-006
- **Description:** Items in `ge=80 / fm=760` (Copa e Cozinha). Classifies each as 'food_beverage' vs 'operational_supply' based on keyword detection in description.
- **Key columns:** `item_code`, `item_description`, `family_code`, `canteen_category`, `issue_id`='CLEAN-006', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-010: int_item__construction_items
- **File:** `models/intermediate/int_item__construction_items.sql`
- **Roadmap item:** CLEAN-007
- **Description:** Items in family 89 (PISO PORCELANATO) or with NCM 69089000 — construction materials in the textile catalog.
- **Key columns:** `item_code`, `item_description`, `family_code`, `ncm_code`, `issue_id`='CLEAN-007', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-011: int_familia__fragmented
- **File:** `models/intermediate/int_familia__fragmented.sql`
- **Roadmap item:** CLEAN-008
- **Description:** Identifies family codes sharing the same `family_description` (CREPE has 6 codes, MALHA has 6, etc.). Flags the suggested canonical code (lowest code number per group).
- **Key columns:** `family_code`, `family_description`, `codes_in_group`, `code_count`, `suggested_canonical_code`, `is_canonical`, `issue_id`='CLEAN-008', `severity`='warning'
- **Tests:** `not_null(family_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-012: int_item__wrong_family
- **File:** `models/intermediate/int_item__wrong_family.sql`
- **Roadmap item:** CLEAN-009
- **Description:** Items in `ge=60` where `item_description` does not contain the `family_description` as a substring (case-insensitive). 1,950 of 2,882 fabric items (67%) flagged.
- **Key columns:** `item_code`, `item_description`, `family_code`, `family_description`, `mismatch_type`, `issue_id`='CLEAN-009', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-013: int_item__roman_series
- **File:** `models/intermediate/int_item__roman_series.sql`
- **Roadmap item:** CLEAN-010
- **Description:** Annual product series (same base name + Roman numeral I/II/III/...) split across different family codes. Uses `regexp_replace` to extract `base_description`, then finds series with multiple distinct `family_code` values.
- **Key columns:** `item_code`, `item_description`, `family_code`, `base_description`, `families_in_series`, `family_count`, `issue_id`='CLEAN-010', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-014: int_item__code_prefix_mismatch
- **File:** `models/intermediate/int_item__code_prefix_mismatch.sql`
- **Roadmap item:** CLEAN-011
- **Description:** ERP convention: first 3 digits of `it-codigo` must equal `fm-codigo`. ~25 items violate this rule. Filtered to `ge=60` 6-digit codes only.
- **Key columns:** `item_code`, `item_description`, `family_code`, `item_code_prefix`, `expected_family_code`, `issue_id`='CLEAN-011', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-015: int_item__cross_group_duplicates
- **File:** `models/intermediate/int_item__cross_group_duplicates.sql`
- **Roadmap item:** CLEAN-012
- **Description:** Same `item_description` appearing in two different `inventory_group_code` values (6-digit codes only, CLEAN-003 cases excluded). ~6 products identified.
- **Key columns:** `item_code`, `item_description`, `inventory_group_code`, `duplicate_item_code`, `duplicate_group_code`, `issue_id`='CLEAN-012', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-016: int_item__ge50_classification
- **File:** `models/intermediate/int_item__ge50_classification.sql`
- **Roadmap item:** CLEAN-013
- **Description:** All 792 items in `ge=50` (ambiguous group). Classifies each as 'has_ge60_duplicate' if an identical description exists in `ge=60`, otherwise 'unique_in_ge50'.
- **Key columns:** `item_code`, `item_description`, `family_code`, `ge60_duplicate_code`, `classification`, `issue_id`='CLEAN-013', `severity`='warning'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-017: int_item__missing_color_ref
- **File:** `models/intermediate/int_item__missing_color_ref.sql`
- **Roadmap item:** CLEAN-014
- **Description:** Fabric items (`ge=60`) with no entry in `class_item_ref`. 2,695 items (96.5%) have no color reference.
- **Key columns:** `item_code`, `item_description`, `family_code`, `obsolescence_flag`, `issue_id`='CLEAN-014', `severity`='info'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-018: int_item__description_field_usage
- **File:** `models/intermediate/int_item__description_field_usage.sql`
- **Roadmap item:** CLEAN-015
- **Description:** Items where `short_description_truncated` (descricao-1) differs from `item_description` (desc-item) — proving truncation. Virtually all items with descriptions > 30 chars are affected.
- **Key columns:** `item_code`, `item_description`, `short_description_truncated`, `desc_item_length`, `short_desc_length`, `truncation_chars`, `issue_id`='CLEAN-015', `severity`='info'
- **Tests:** `not_null(item_code)`
- **Status:** ✅ green
- **Created:** 2026-03-24

---

## Mart Layer (4 models — materialized: table)

### MOD-019: mart_audit__data_quality_issues
- **File:** `models/marts/mart_audit__data_quality_issues.sql`
- **Description:** Unified issue registry. Consolidates all 15 intermediate models via UNION ALL into a single table with consistent schema. One row per flagged item per issue.
- **Key columns:** `issue_id`, `severity`, `issue_type`, `item_code`, `item_description`, `family_code`, `inventory_group_code`, `obsolescence_flag`, `detail_a`, `detail_b`, `detail_c`, `is_resolved`, `resolved_by`, `resolved_at`, `resolution_notes`
- **Tests:** `not_null(issue_id)`, `not_null(item_code)`, `not_null(item_description)`, `not_null(severity)`, `accepted_values(issue_id, [CLEAN-001..CLEAN-015])`, `accepted_values(severity, [critical, warning, info])`
- **Row count:** ~6,000+ rows (sum of all intermediate model outputs)
- **Roadmap items:** All CLEAN-001 through CLEAN-015
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-020: mart_catalog__items_clean
- **File:** `models/marts/mart_catalog__items_clean.sql`
- **Description:** Annotated item catalog with quality flags and safe automated exclusions. Hard exclusions (is_active=false): ge=91 fixed assets, fm=89 construction, 5-digit ghost codes, food/beverage canteen items. Soft flags (boolean columns): `flag_ncm_conflict`, `flag_exact_duplicate`, `flag_wrong_family`, `flag_roman_series_split`, `flag_code_prefix_mismatch`, `flag_missing_color_ref`, `flag_ge50_ambiguous`. Also has `total_issue_flags` count.
- **Key columns:** `item_code` (PK), `item_description`, `inventory_group_code`, `family_code`, `ncm_code`, `obsolescence_flag`, `is_active`, `total_issue_flags`, `flag_*` (8 boolean columns)
- **Tests:** `unique(item_code)`, `not_null(item_code)`, `not_null(item_description)`, `not_null(inventory_group_code)`, `not_null(family_code)`, `not_null(is_active)`, `not_null(flag_ncm_conflict)`, `not_null(flag_exact_duplicate)`, `not_null(flag_wrong_family)`
- **Roadmap items:** All CLEAN-001 through CLEAN-015
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-021: mart_catalog__families_clean
- **File:** `models/marts/mart_catalog__families_clean.sql`
- **Description:** Annotated family catalog. Joins `stg_erp__familia` with fragmentation analysis from `int_familia__fragmented`. Includes item counts, canonical flag, and suggested consolidation targets.
- **Key columns:** `family_code` (PK), `family_description`, `default_ncm_code`, `total_items`, `is_canonical`, `flag_fragmented_family`, `suggested_canonical_code`, `codes_in_group`
- **Tests:** `unique(family_code)`, `not_null(family_code)`, `not_null(family_description)`, `not_null(total_items)`, `not_null(is_canonical)`, `not_null(flag_fragmented_family)`
- **Roadmap items:** CLEAN-008
- **Status:** ✅ green
- **Created:** 2026-03-24

### MOD-022: mart_audit__dq_summary
- **File:** `models/marts/mart_audit__dq_summary.sql`
- **Description:** 15-row executive summary, one row per CLEAN-xxx issue. Aggregates affected item counts from `mart_audit__data_quality_issues` and joins static metadata (problem description, recommended action, execution order). Groups by `issue_id` only — NOT by `issue_type` — to prevent CLEAN-003 row duplication (which has two sub-types: 'truncated ghost' and 'canonical').
- **Key columns:** `issue_id` (PK), `severity`, `issue_type`, `problem_description`, `affected_items`, `total_flags`, `recommended_action`, `recommended_execution_order`
- **Tests:** `unique(issue_id)`, `not_null(issue_id)`, `not_null(affected_items)`, `not_null(recommended_execution_order)`
- **Roadmap items:** All CLEAN-001 through CLEAN-015
- **Status:** ✅ green
- **Created:** 2026-03-24

---

## Macro

### create_sqlite_source_views()
- **File:** `macros/create_source_views.sql`
- **Called via:** `on-run-start` hook in `dbt_project.yml`
- **Description:** Workaround for DuckDB v1.5.1 + sqlite_scanner `ATTACH TYPE SQLITE` bug (corrupts block-comment parsing). Creates 14 `CREATE OR REPLACE VIEW main.erp_<table>` using `sqlite_scan('/app/databases/dtsulv5.sqlite', '<table>')` before any model runs. Tables: item, familia, class_item_ref, saldo-estoq, grup-estoque, movto-estoq, it-nota-fisc, nota-fiscal, ped-item, ped-venda, cliente, fornecedor, referencia, ref-item.

---

## Summary

| Layer | Count | Materialization |
|-------|-------|-----------------|
| Staging | 3 | view |
| Intermediate | 15 | view |
| Marts | 4 | table |
| **Total** | **22** | — |
