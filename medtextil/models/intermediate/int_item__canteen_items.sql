-- int_item__canteen_items.sql
-- CLEAN-006: Food, beverages and canteen items (ge=80, fm=760) should not exist
-- in the main textile product catalog. They pollute product searches and reports.
-- Excludes basic hygiene/cleaning supplies that may still be needed operationally.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

-- Copa e Cozinha family (fm=760) within miscellaneous group (ge=80)
copa_items as (
    select
        item_code,
        item_description,
        ncm_code,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        -- Classify as food/beverage vs operational supply
        case
            when item_description like '%AGUA SANITARIA%'
              or item_description like '%ALCOOL%'
              or item_description like '%DETERGENTE%'
              or item_description like '%SABONETE%'
              or item_description like '%PAPEL TOALHA%'
              or item_description like '%PAPEL HIGIENICO%'
              or item_description like '%COPO DESCARTAVEL%'
              or item_description like '%SACO LIXO%'
              or item_description like '%DESINFETANTE%'
              or item_description like '%GUARDANAPO%'
            then 'operational_supply'
            else 'food_beverage'
        end as item_category

    from items
    where inventory_group_code = '80'
      and family_code = '760'
),

flagged as (
    select
        'CLEAN-006'             as issue_id,
        'warning'               as severity,
        'canteen item in product catalog' as issue_type,
        item_code,
        item_description,
        ncm_code,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        item_category,
        case item_category
            when 'food_beverage'
            then 'Inactivate (cod-obsoleto=4) -- food/beverage should not be in product catalog'
            else 'Review -- basic operational supply, may be kept if still in use'
        end as recommended_action

    from copa_items
)

select * from flagged
order by item_category, item_description
