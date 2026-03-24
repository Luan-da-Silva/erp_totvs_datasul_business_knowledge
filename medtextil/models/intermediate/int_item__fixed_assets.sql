-- int_item__fixed_assets.sql
-- CLEAN-002: Items in ge-codigo=91 are fixed assets (vehicles, IT equipment, furniture)
-- that should be in the fixed assets module, NOT in the inventory catalog.
-- Their presence distorts stock balances, cost calculations, and inventory reports.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

fixed_assets as (
    select
        'CLEAN-002'         as issue_id,
        'critical'          as severity,
        'fixed asset in inventory' as issue_type,
        item_code,
        item_description,
        ncm_code,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        unit_of_measure

    from items
    where inventory_group_code = '91'
)

select * from fixed_assets
order by item_description
