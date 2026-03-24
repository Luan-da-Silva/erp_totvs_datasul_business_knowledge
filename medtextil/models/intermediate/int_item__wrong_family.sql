-- int_item__wrong_family.sql
-- CLEAN-009: Items whose description does not match the family name.
-- 1,950 of 2,882 fabric items (67%) appear to be in the wrong family.
-- Note: some mismatches are legitimate (commercial names != fiber type).
-- This model surfaces all potential mismatches for human review.

with items as (
    select * from {{ ref('stg_erp__item') }}
    where inventory_group_code = '60'  -- finished fabrics only
),

families as (
    select * from {{ ref('stg_erp__familia') }}
),

-- Join items to their family and check if family description appears in item description
items_with_family as (
    select
        i.item_code,
        i.item_description,
        i.family_code,
        i.inventory_group_code,
        i.obsolescence_flag,
        i.item_code_prefix,
        f.family_description,
        -- Does the item description contain the family name? (case-insensitive)
        -- If not, it's a candidate for reclassification
        upper(i.item_description) like '%' || upper(f.family_description) || '%' as description_matches_family,
        -- Does the item code prefix match the family code?
        i.item_code_prefix = i.family_code                                        as code_prefix_matches_family

    from items i
    left join families f on f.family_code = i.family_code
),

mismatched as (
    select
        'CLEAN-009'                                                     as issue_id,
        'warning'                                                       as severity,
        'item in wrong family'                                          as issue_type,
        item_code,
        item_description,
        family_code                                                     as current_family_code,
        family_description                                              as current_family_name,
        inventory_group_code,
        obsolescence_flag,
        item_code_prefix,
        description_matches_family,
        code_prefix_matches_family,
        case
            when not code_prefix_matches_family and not description_matches_family
            then 'high_confidence_mismatch'
            when not description_matches_family
            then 'description_mismatch'
            else 'code_prefix_mismatch'
        end                                                             as mismatch_type

    from items_with_family
    where not description_matches_family
       or not code_prefix_matches_family
)

select * from mismatched
order by mismatch_type, current_family_name, item_code
