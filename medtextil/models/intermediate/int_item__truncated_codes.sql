-- int_item__truncated_codes.sql
-- CLEAN-003: Items registered with truncated codes (5 digits instead of 6), creating
-- ghost records alongside their correct 6-digit counterparts.
-- Known pairs: 11002/110002, 12035/120035, 80009/800094

with items as (
    select * from {{ ref('stg_erp__item') }}
),

-- Items with 5-digit codes that have a 6-digit sibling with same description
truncated as (
    select
        short.item_code             as truncated_code,
        correct.item_code           as canonical_code,
        short.item_description,
        short.inventory_group_code  as truncated_group,
        correct.inventory_group_code as canonical_group,
        short.family_code           as truncated_family,
        correct.family_code         as canonical_family,
        short.obsolescence_flag     as truncated_obsolete,
        correct.obsolescence_flag   as canonical_obsolete

    from items short
    join items correct
        on short.item_description = correct.item_description
        and short.item_code_length = 5
        and correct.item_code_length = 6
        -- the canonical 6-digit code is the truncated padded with a leading zero
        -- e.g. 11002 -> 110002 doesn't follow that pattern but descriptions match
),

-- Also flag the canonical codes so we can see both sides
all_affected as (
    -- truncated side
    select
        'CLEAN-003'                 as issue_id,
        'critical'                  as severity,
        'truncated code - ghost'    as issue_type,
        truncated_code              as item_code,
        item_description,
        truncated_group             as inventory_group_code,
        truncated_family            as family_code,
        truncated_obsolete          as obsolescence_flag,
        canonical_code              as paired_item_code,
        'truncated (5-digit)'       as role

    from truncated

    union all

    -- canonical side
    select
        'CLEAN-003'                 as issue_id,
        'critical'                  as severity,
        'truncated code - canonical' as issue_type,
        canonical_code              as item_code,
        item_description,
        canonical_group             as inventory_group_code,
        canonical_family            as family_code,
        canonical_obsolete          as obsolescence_flag,
        truncated_code              as paired_item_code,
        'canonical (6-digit)'       as role

    from truncated
)

select * from all_affected
order by item_description, role
