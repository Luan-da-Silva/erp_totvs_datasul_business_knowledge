-- int_item__missing_color_ref.sql
-- CLEAN-014: 96.5% of fabric items (ge=60) have no color/reference entry in
-- class_item_ref. This prevents color-based performance analysis and may
-- complicate order fulfillment for color-specific requests.

with items as (
    select * from {{ ref('stg_erp__item') }}
    where inventory_group_code = '60'  -- finished fabrics only
),

color_refs as (
    select
        item_code,
        count(*) as ref_count
    from {{ ref('stg_erp__class_item_ref') }}
    group by item_code
),

coverage as (
    select
        i.item_code,
        i.item_description,
        i.family_code,
        i.inventory_group_code,
        i.obsolescence_flag,
        coalesce(cr.ref_count, 0)   as color_ref_count,
        case
            when cr.item_code is not null then 'has_color_refs'
            else 'no_color_refs'
        end                         as color_coverage_status

    from items i
    left join color_refs cr on cr.item_code = i.item_code
),

missing_coverage as (
    select
        'CLEAN-014'                                             as issue_id,
        'info'                                                  as severity,
        'no color reference'                                    as issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        color_ref_count,
        color_coverage_status,
        'Add color/reference entries to class_item_ref for commercially active items. '
        || 'Check if cod-refer in ped-item / it-nota-fisc is being used instead.' as recommended_action

    from coverage
    where color_coverage_status = 'no_color_refs'
)

select * from missing_coverage
order by family_code, item_description
