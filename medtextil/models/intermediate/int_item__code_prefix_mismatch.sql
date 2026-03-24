-- int_item__code_prefix_mismatch.sql
-- CLEAN-011: ERP convention: first 3 digits of it-codigo must equal fm-codigo.
-- e.g. item 535xxx -> family 535. ~25 items violate this rule in ge=60.
-- The code prefix is a reliable guide for the correct family assignment.

with items as (
    select * from {{ ref('stg_erp__item') }}
    where inventory_group_code = '60'
      and item_code_length = 6
),

families as (
    select * from {{ ref('stg_erp__familia') }}
),

mismatches as (
    select
        'CLEAN-011'                                         as issue_id,
        'warning'                                           as severity,
        'item code prefix vs family mismatch'               as issue_type,
        i.item_code,
        i.item_description,
        i.family_code                                       as current_family_code,
        f_current.family_description                        as current_family_name,
        i.item_code_prefix                                  as prefix_implied_family_code,
        f_implied.family_description                        as prefix_implied_family_name,
        i.inventory_group_code,
        i.obsolescence_flag,
        case
            when f_implied.family_code is not null
            then 'Reclassify to family ' || i.item_code_prefix || ' (' || f_implied.family_description || ')'
            else 'Prefix ' || i.item_code_prefix || ' has no matching family -- review manually'
        end                                                 as recommended_action

    from items i
    left join families f_current on f_current.family_code = i.family_code
    left join families f_implied on f_implied.family_code = i.item_code_prefix
    -- Only flag true mismatches (prefix != current family)
    where i.item_code_prefix != i.family_code
)

select * from mismatches
order by current_family_name, item_code
