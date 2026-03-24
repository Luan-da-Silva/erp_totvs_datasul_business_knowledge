-- int_item__ge50_classification.sql
-- CLEAN-013: 792 fabric items in ge=50 whose classification is ambiguous.
-- No clear business definition exists for ge=50 vs ge=60.
-- Some are confirmed duplicates of ge=60 items; others may be "fabrics without
-- stock control" or historical misclassifications.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

ge50_items as (
    select * from items
    where inventory_group_code = '50'
),

ge60_items as (
    select * from items
    where inventory_group_code = '60'
),

-- Flag ge=50 items that have a confirmed duplicate in ge=60
ge50_with_ge60_match as (
    select
        'CLEAN-013'                                 as issue_id,
        'warning'                                   as severity,
        'ge50 item with ge60 duplicate'             as issue_type,
        g50.item_code,
        g50.item_description,
        g50.ncm_code,
        g50.family_code,
        g50.inventory_group_code,
        g50.obsolescence_flag,
        g60.item_code                               as ge60_counterpart_code,
        'Confirmed duplicate of ge=60 item '
        || g60.item_code
        || '. Inactivate ge=50 record; verify no open orders or stock balances.' as recommended_action,
        true                                        as has_ge60_duplicate

    from ge50_items g50
    inner join ge60_items g60
        on g50.item_description = g60.item_description
),

-- Flag ge=50 items without a ge=60 duplicate (need business rule clarification)
ge50_no_match as (
    select
        'CLEAN-013'                                 as issue_id,
        'warning'                                   as severity,
        'ge50 item without ge60 counterpart'        as issue_type,
        g50.item_code,
        g50.item_description,
        g50.ncm_code,
        g50.family_code,
        g50.inventory_group_code,
        g50.obsolescence_flag,
        null                                        as ge60_counterpart_code,
        'No ge=60 duplicate found. Clarify with planning team if ge=50 means '
        || '"fabric without stock control" or is a historical error. '
        || 'Migrate to ge=60 if active.' as recommended_action,
        false                                       as has_ge60_duplicate

    from ge50_items g50
    where not exists (
        select 1 from ge60_items g60
        where g60.item_description = g50.item_description
    )
)

select * from ge50_with_ge60_match
union all
select * from ge50_no_match
order by has_ge60_duplicate desc, item_description
