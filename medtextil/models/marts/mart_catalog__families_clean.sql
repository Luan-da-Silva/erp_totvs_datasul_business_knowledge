-- mart_catalog__families_clean.sql
-- Clean family catalog for MEDTEXTIL.
-- Annotates each family with its duplication status (CLEAN-008):
--   - Fragmented families get a flag and the suggested canonical code.
--   - Item counts per family provide a basis for consolidation decisions.
-- Does NOT auto-merge families -- that requires ERP-side action (fm-codigo updates
-- on all linked items). This mart provides the analysis layer for that work.

{{ config(materialized='table') }}

with families as (
    select * from {{ ref('stg_erp__familia') }}
),

items as (
    select * from {{ ref('stg_erp__item') }}
),

fragmented_families as (
    select * from {{ ref('int_familia__fragmented') }}
),

-- Items count per family (active items only)
items_per_family as (
    select
        family_code,
        count(*)                                    as total_items,
        sum(case when obsolescence_flag != '4' then 1 else 0 end) as active_items,
        count(distinct inventory_group_code)        as distinct_groups

    from items
    group by family_code
),

-- Fragmentation info per family code
frag_info as (
    select distinct
        family_code,
        codes_for_same_description,
        all_family_codes,
        suggested_canonical_code,
        role

    from fragmented_families
),

-- Final clean family catalog with annotations
clean_families as (
    select
        f.family_code,
        f.family_description,
        f.default_ncm_code,
        f.unit_of_measure,

        -- Item counts
        coalesce(ipf.total_items, 0)            as total_items,
        coalesce(ipf.active_items, 0)           as active_items,
        coalesce(ipf.distinct_groups, 0)        as distinct_inventory_groups,

        -- Fragmentation flags (CLEAN-008)
        fi.codes_for_same_description           is not null as flag_fragmented_family,
        coalesce(fi.codes_for_same_description, 1)          as sibling_code_count,
        fi.all_family_codes                                 as all_sibling_codes,
        fi.suggested_canonical_code,
        coalesce(fi.role, 'unique')                         as family_role,

        -- Is this the suggested canonical? Canonical families should be kept.
        coalesce(fi.role, 'unique') in ('suggested_canonical', 'unique') as is_canonical

    from families f
    left join items_per_family ipf on ipf.family_code = f.family_code
    left join frag_info fi on fi.family_code = f.family_code
)

select * from clean_families
order by family_description, family_code
