-- int_item__cross_group_duplicates.sql
-- CLEAN-012: Products that exist in two different ge-codigo groups with the same description.
-- This fragments the stock and sales history across groups.
-- Excludes the truncated-code pairs already covered by CLEAN-003.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

-- Self-join to find items with identical descriptions in different groups
cross_group_pairs as (
    select
        a.item_code          as item_code_a,
        b.item_code          as item_code_b,
        a.item_description,
        a.inventory_group_code as group_a,
        b.inventory_group_code as group_b,
        a.family_code        as family_code_a,
        b.family_code        as family_code_b,
        a.ncm_code           as ncm_code_a,
        b.ncm_code           as ncm_code_b,
        a.obsolescence_flag  as obsolete_a,
        b.obsolescence_flag  as obsolete_b

    from items a
    join items b
        on a.item_description = b.item_description
       and a.item_code < b.item_code  -- avoid duplicate pairs
       and a.inventory_group_code != b.inventory_group_code
    -- Exclude truncated code pairs (handled in CLEAN-003)
    -- Truncated codes have 5-digit item codes
    where length(trim(a.item_code)) = 6
      and length(trim(b.item_code)) = 6
),

-- Flatten into one row per affected item
all_affected_items as (
    select
        'CLEAN-012'                                                         as issue_id,
        'warning'                                                           as severity,
        'cross-group duplicate'                                             as issue_type,
        item_code_a                                                         as item_code,
        item_description,
        group_a                                                             as inventory_group_code,
        family_code_a                                                       as family_code,
        ncm_code_a                                                          as ncm_code,
        obsolete_a                                                          as obsolescence_flag,
        item_code_b                                                         as paired_item_code,
        group_b                                                             as paired_group_code,
        'Determine correct group; inactivate duplicate. Check saldo-estoq for active balances.' as recommended_action

    from cross_group_pairs

    union all

    select
        'CLEAN-012'                     as issue_id,
        'warning'                       as severity,
        'cross-group duplicate'         as issue_type,
        item_code_b                     as item_code,
        item_description,
        group_b                         as inventory_group_code,
        family_code_b                   as family_code,
        ncm_code_b                      as ncm_code,
        obsolete_b                      as obsolescence_flag,
        item_code_a                     as paired_item_code,
        group_a                         as paired_group_code,
        'Determine correct group; inactivate duplicate. Check saldo-estoq for active balances.' as recommended_action

    from cross_group_pairs
)

select * from all_affected_items
order by item_description, item_code
