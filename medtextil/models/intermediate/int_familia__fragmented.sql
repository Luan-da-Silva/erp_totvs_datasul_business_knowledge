-- int_familia__fragmented.sql
-- CLEAN-008: 14 fabric types have multiple family codes with the same description.
-- This prevents consolidated analysis by fabric type and fragments sorting reports.
-- e.g. CREPE has 6 codes (530,535,536,537,538,539), MALHA has 6 codes.

with families as (
    select * from {{ ref('stg_erp__familia') }}
),

items as (
    select * from {{ ref('stg_erp__item') }}
),

-- Count items per family to help identify the canonical (most populated) code
items_per_family as (
    select
        family_code,
        count(*) as item_count

    from items
    group by family_code
),

-- Find families with duplicate descriptions
duplicate_family_groups as (
    select
        family_description,
        count(*)                                                as code_count,
        string_agg(family_code, ' | ' order by family_code)    as all_family_codes,
        min(family_code)                                        as min_code,  -- often the canonical
        max(family_code)                                        as max_code

    from families
    group by family_description
    having count(*) > 1
),

-- One row per fragmented family code, with item count context
fragmented_families as (
    select
        'CLEAN-008'                             as issue_id,
        'warning'                               as severity,
        'fragmented family'                     as issue_type,
        f.family_code,
        f.family_description,
        d.code_count                            as codes_for_same_description,
        d.all_family_codes,
        d.min_code                              as suggested_canonical_code,
        coalesce(ipf.item_count, 0)             as items_linked,
        case
            when f.family_code = d.min_code then 'suggested_canonical'
            else 'redundant'
        end                                     as role

    from families f
    inner join duplicate_family_groups d
        on f.family_description = d.family_description
    left join items_per_family ipf
        on f.family_code = ipf.family_code
)

select * from fragmented_families
order by family_description, family_code
