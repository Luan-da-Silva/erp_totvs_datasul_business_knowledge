-- int_item__construction_items.sql
-- CLEAN-007: 2 ceramic tile (porcelanato) items with NCM 69089000 are registered
-- under ge=60 (finished fabrics), family 89 (PISO PORCELANATO).
-- They belong to a completely different industry and pollute the textile catalog.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

construction_items as (
    select
        'CLEAN-007'                     as issue_id,
        'warning'                       as severity,
        'construction item in textile catalog' as issue_type,
        item_code,
        item_description,
        ncm_code,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        'Inactivate item (cod-obsoleto=4) and consider removing family 89 (PISO PORCELANATO) '
        || 'from familia table. Verify no stock movements in movto-estoq or open NFs.' as recommended_action

    from items
    where family_code = '89'
       or ncm_code = '69089000'
)

select * from construction_items
order by item_code
