# Pipeline

Pipeline inventory: models, schedules, dependencies.
Project: MEDTEXTIL IMPORTACAO — dbt Data Quality Pipeline
Last full build: **73/73 PASS** (2026-03-24)

---

## Pipeline Inventory

| Metric | Value |
|--------|-------|
| Models | 22 (3 staging, 15 intermediate, 4 marts) |
| Data tests | 50 (all passing) |
| Sources | 1 (`erp`, 3 declared tables) |
| SQLite views created by hook | 14 |
| Materializations | 18 views, 4 tables |
| DAG depth | 3 (staging → intermediate → mart) |
| dbt version | 1.11.7 |
| Adapter | dbt-duckdb 1.10.1 |
| DuckDB version | 1.5.1 |
| Source ERP | SQLite `/app/databases/dtsulv5.sqlite` |
| Output warehouse | DuckDB `/data/databases/medtextil.duckdb` |

---

## Source Configuration

```yaml
# ~/.dbt/profiles.yml
medtextil:
  target: dev
  outputs:
    dev:
      type: duckdb
      path: /data/databases/medtextil.duckdb
      schema: main
      threads: 4
      extensions:
        - sqlite_scanner
      settings:
        sqlite_all_varchar: true
```

**Critical notes:**
- `sqlite_all_varchar: true` — forces all SQLite columns to VARCHAR, preventing date/integer conversion failures with TOTVS/Datasul's mixed-type storage
- No `attach:` block — ATTACH TYPE SQLITE corrupts DuckDB v1.5.1 block-comment parser; use `sqlite_scan()` views instead (see `on-run-start` hook)

---

## on-run-start Hook

```yaml
# dbt_project.yml
on-run-start:
  - "{{ create_sqlite_source_views() }}"
```

The macro `create_sqlite_source_views()` runs before any model executes. It creates 14 `CREATE OR REPLACE VIEW main.erp_<table>` views backed by `sqlite_scan()`:

| View Name | SQLite Table | Used by |
|-----------|-------------|---------|
| `erp_item` | `item` | stg_erp__item |
| `erp_familia` | `familia` | stg_erp__familia |
| `erp_class_item_ref` | `class_item_ref` | stg_erp__class_item_ref |
| `erp_saldo_estoq` | `saldo-estoq` | (reserved for future models) |
| `erp_grup_estoque` | `grup-estoque` | (reserved) |
| `erp_movto_estoq` | `movto-estoq` | (reserved) |
| `erp_it_nota_fisc` | `it-nota-fisc` | (reserved) |
| `erp_nota_fiscal` | `nota-fiscal` | (reserved) |
| `erp_ped_item` | `ped-item` | (reserved) |
| `erp_ped_venda` | `ped-venda` | (reserved) |
| `erp_cliente` | `cliente` | (reserved) |
| `erp_fornecedor` | `fornecedor` | (reserved) |
| `erp_referencia` | `referencia` | (reserved) |
| `erp_ref_item` | `ref-item` | (reserved) |

---

## Dependency Graph (full)

```
mart_audit__dq_summary
  └── mart_audit__data_quality_issues
        ├── int_item__ncm_conflicts          (CLEAN-001)
        │     └── stg_erp__item
        ├── int_item__fixed_assets           (CLEAN-002)
        │     └── stg_erp__item
        ├── int_item__truncated_codes        (CLEAN-003)
        │     └── stg_erp__item
        ├── int_item__exact_duplicates       (CLEAN-004)
        │     └── stg_erp__item
        ├── int_item__wrong_group            (CLEAN-005)
        │     └── stg_erp__item
        ├── int_item__canteen_items          (CLEAN-006)
        │     └── stg_erp__item
        ├── int_item__construction_items     (CLEAN-007)
        │     └── stg_erp__item
        ├── int_familia__fragmented          (CLEAN-008)
        │     └── stg_erp__familia
        ├── int_item__wrong_family           (CLEAN-009)
        │     ├── stg_erp__item
        │     └── stg_erp__familia
        ├── int_item__roman_series           (CLEAN-010)
        │     ├── stg_erp__item
        │     └── stg_erp__familia
        ├── int_item__code_prefix_mismatch   (CLEAN-011)
        │     └── stg_erp__item
        ├── int_item__cross_group_duplicates (CLEAN-012)
        │     └── stg_erp__item
        ├── int_item__ge50_classification    (CLEAN-013)
        │     └── stg_erp__item
        ├── int_item__missing_color_ref      (CLEAN-014)
        │     ├── stg_erp__item
        │     └── stg_erp__class_item_ref
        └── int_item__description_field_usage (CLEAN-015)
              └── stg_erp__item

mart_catalog__items_clean
  ├── stg_erp__item
  ├── int_item__ncm_conflicts
  ├── int_item__exact_duplicates
  ├── int_item__wrong_family
  ├── int_item__roman_series
  ├── int_item__code_prefix_mismatch
  ├── int_item__missing_color_ref
  └── int_item__ge50_classification

mart_catalog__families_clean
  ├── stg_erp__familia
  └── int_familia__fragmented
```

---

## Model-to-Roadmap Mapping

| CLEAN ID | Intermediate Model | Description | Affected Records |
|----------|-------------------|-------------|-----------------|
| CLEAN-001 | int_item__ncm_conflicts | NCM conflict in duplicate items | 3 |
| CLEAN-002 | int_item__fixed_assets | Fixed assets in inventory catalog | 33 |
| CLEAN-003 | int_item__truncated_codes | 5-digit ghost codes | 6 (3 pairs) |
| CLEAN-004 | int_item__exact_duplicates | Exact description duplicates | 27 groups / 31 excess |
| CLEAN-005 | int_item__wrong_group | Fiber/yarn items in ge=60 | 2 |
| CLEAN-006 | int_item__canteen_items | Canteen/food items in catalog | 82 |
| CLEAN-007 | int_item__construction_items | Construction items in textile catalog | 2 |
| CLEAN-008 | int_familia__fragmented | Fragmented family codes | 14 types / ~40 extra codes |
| CLEAN-009 | int_item__wrong_family | Items in wrong family | 1,950 |
| CLEAN-010 | int_item__roman_series | Roman numeral series split across families | ~50 |
| CLEAN-011 | int_item__code_prefix_mismatch | item_code prefix != family_code | ~25 |
| CLEAN-012 | int_item__cross_group_duplicates | Cross-group duplicates | ~12 |
| CLEAN-013 | int_item__ge50_classification | ge=50 ambiguous classification | 792 |
| CLEAN-014 | int_item__missing_color_ref | No color reference in class_item_ref | 2,695 |
| CLEAN-015 | int_item__description_field_usage | descricao-1 truncation (use desc-item) | virtually all |

---

## Recommended Execution Order

Per SQL Agent roadmap (also encoded in `mart_audit__dq_summary.recommended_execution_order`):

1. CLEAN-001 — resolve NCM before any deletions (fiscal compliance risk)
2. CLEAN-003 — fix truncated codes (prerequisite for deduplication)
3. CLEAN-004 + CLEAN-005 — deduplicate after correcting codes
4. CLEAN-002 + CLEAN-006 + CLEAN-007 — remove out-of-scope items
5. CLEAN-008 — consolidate families (basis for reclassification)
6. CLEAN-009 + CLEAN-010 + CLEAN-011 — reclassify items into correct families
7. CLEAN-012 + CLEAN-013 — resolve cross-group duplicates
8. CLEAN-014 + CLEAN-015 — incremental improvements

---

## Key Architectural Decisions

1. **`sqlite_scan()` views over `ATTACH TYPE SQLITE`** — Workaround for DuckDB v1.5.1 bug where ATTACH corrupts block-comment parsing. All 14 source tables exposed as views via `on-run-start` macro.

2. **Intermediate layer as `view` not `ephemeral`** — `ephemeral` triggers DuckDB CTE inlining crash (`INTERNAL Error: vector of size 0`) with SQLite-backed sources. Views avoid the optimizer path that causes the bug.

3. **UNION ALL mart over individual mart-per-issue** — `mart_audit__data_quality_issues` consolidates all 15 issues into a single queryable table, enabling cross-issue analysis and simplified BI connection.

4. **Quality flags over hard deletes in `mart_catalog__items_clean`** — Only clear-cut automated exclusions (ge=91, fm=89, 5-digit ghosts, food items) are marked `is_active=false`. Ambiguous cases get boolean flag columns for human review.

5. **Issue aggregation by `issue_id` only in summary** — `mart_audit__dq_summary` groups by `issue_id` alone to prevent row duplication from CLEAN-003's two sub-types ('truncated ghost' / 'canonical').

---

## How to Run

```bash
# Full pipeline build (run + test)
/home/maestro/.local/bin/dbt build

# Individual model
/home/maestro/.local/bin/dbt build --select mart_audit__dq_summary

# All staging
/home/maestro/.local/bin/dbt build --select staging.*

# Model + all upstream
/home/maestro/.local/bin/dbt build --select +mart_catalog__items_clean

# Tests only
/home/maestro/.local/bin/dbt test

# View compiled SQL
/home/maestro/.local/bin/dbt compile --select int_item__ncm_conflicts
```

All commands must be run from `/home/maestro/medtextil/`.
