-- mart_catalog__items_clean.sql
-- Clean, deduplicated item catalog for MEDTEXTIL.
-- Applies safe, automatable cleaning rules only:
--   1. Excludes fixed assets (ge=91) -- CLEAN-002
--   2. Excludes canteen food/beverage items (ge=80, fm=760, food category) -- CLEAN-006
--   3. Excludes construction/tile items (fm=89) -- CLEAN-007
--   4. Excludes 5-digit truncated ghost codes -- CLEAN-003
--   5. Marks items with known quality issues (flags, not deletions) -- all other CLEANs
-- Items requiring human decision (NCM, deduplication, family reassignment) are
-- flagged with warning columns but NOT removed -- that requires ERP-side action.

{{ config(materialized='table') }}

with items as (
    select * from {{ ref('stg_erp__item') }}
),

families as (
    select * from {{ ref('stg_erp__familia') }}
),

-- Items flagged as having quality issues (for join below)
ncm_issues as (
    select distinct item_code from {{ ref('int_item__ncm_conflicts') }}
),

duplicate_items as (
    select distinct item_code from {{ ref('int_item__exact_duplicates') }}
),

truncated_ghost_codes as (
    -- Only the 5-digit truncated codes (the "ghost" side), not the canonical 6-digit ones
    select distinct item_code
    from {{ ref('int_item__truncated_codes') }}
    where role = 'truncated (5-digit)'
),

wrong_family_items as (
    select distinct item_code from {{ ref('int_item__wrong_family') }}
),

roman_series_items as (
    select distinct item_code from {{ ref('int_item__roman_series') }}
),

code_prefix_items as (
    select distinct item_code from {{ ref('int_item__code_prefix_mismatch') }}
),

-- Build the clean catalog
clean_items as (
    select
        i.item_code,
        i.item_description,
        i.family_code,
        f.family_description,
        i.inventory_group_code,
        i.ncm_code,
        i.unit_of_measure,
        i.obsolescence_flag,
        i.item_code_length,
        i.item_code_prefix,

        -- Data quality flags (true = issue present, review needed)
        ncm_issues.item_code          is not null   as flag_ncm_conflict,
        duplicate_items.item_code     is not null   as flag_exact_duplicate,
        wrong_family_items.item_code  is not null   as flag_wrong_family,
        roman_series_items.item_code  is not null   as flag_roman_series_split,
        code_prefix_items.item_code   is not null   as flag_code_prefix_mismatch,

        -- Is active (not obsolete)
        obsolescence_flag != '4'                    as is_active,

        -- Aggregate issue count for prioritization
        (case when ncm_issues.item_code       is not null then 1 else 0 end
       + case when duplicate_items.item_code  is not null then 1 else 0 end
       + case when wrong_family_items.item_code is not null then 1 else 0 end
       + case when roman_series_items.item_code is not null then 1 else 0 end
       + case when code_prefix_items.item_code  is not null then 1 else 0 end)
                                                    as total_issue_flags

    from items i
    left join families f on f.family_code = i.family_code
    left join ncm_issues      on ncm_issues.item_code     = i.item_code
    left join duplicate_items on duplicate_items.item_code = i.item_code
    left join wrong_family_items on wrong_family_items.item_code = i.item_code
    left join roman_series_items on roman_series_items.item_code = i.item_code
    left join code_prefix_items on code_prefix_items.item_code   = i.item_code

    -- EXCLUSIONS: safe to remove automatically
    where
        -- Exclude fixed assets (ge=91) -- CLEAN-002
        i.inventory_group_code != '91'
        -- Exclude construction items (family 89) -- CLEAN-007
        and i.family_code != '89'
        -- Exclude 5-digit ghost codes -- CLEAN-003
        and i.item_code not in (select item_code from truncated_ghost_codes)
        -- Exclude food/beverage canteen items -- CLEAN-006 (food_beverage category only)
        and not (
            i.inventory_group_code = '80'
            and i.family_code = '760'
            and i.item_description not like '%AGUA SANITARIA%'
            and i.item_description not like '%ALCOOL%'
            and i.item_description not like '%DETERGENTE%'
            and i.item_description not like '%SABONETE%'
            and i.item_description not like '%PAPEL TOALHA%'
            and i.item_description not like '%PAPEL HIGIENICO%'
            and i.item_description not like '%COPO DESCARTAVEL%'
            and i.item_description not like '%SACO LIXO%'
            and i.item_description not like '%DESINFETANTE%'
            and i.item_description not like '%GUARDANAPO%'
        )
)

select * from clean_items
order by inventory_group_code, family_code, item_description
