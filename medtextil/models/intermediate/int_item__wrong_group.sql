-- int_item__wrong_group.sql
-- CLEAN-005: Items 110002 and 120035 are raw materials (fiber/yarn, ge=10)
-- but were registered in ge=60 (finished fabrics) due to the code truncation
-- issue (CLEAN-003). After deduplication, these codes need their ge corrected.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

-- Items that are fibers/yarns by description but classified under finished fabrics (ge=60)
-- Pattern: item description matches fiber/yarn keywords AND ge=60 (should be ge=10)
wrong_group_items as (
    select
        'CLEAN-005'                                                         as issue_id,
        'critical'                                                          as severity,
        'wrong inventory group'                                             as issue_type,
        item_code,
        item_description,
        ncm_code,
        family_code,
        inventory_group_code                                                as current_group,
        obsolescence_flag,
        '10'                                                                as recommended_group,
        'Items are raw material (fiber/yarn) but registered under ge=60 (finished fabrics). '
        || 'Linked to code truncation issue (CLEAN-003): truncated counterpart is in ge=10.' as reason
    from items
    where inventory_group_code = '60'
      and (
        -- fibers
        item_description like '%FIBRA%VISCOSE%'
        or item_description like '%FIBRA%DESCONTINUA%'
        or item_description like '%FIBRA%POLIESTER%'
        or item_description like '%FIBRA%ALGODAO%'
        -- yarns / fios
        or item_description like 'FIO %'
        or item_description like '% FIO %'
      )
      -- only flag items whose family code aligns with fiber/yarn families (fm-codigo starting with 1x)
      and cast(family_code as integer) < 200
)

select * from wrong_group_items
order by item_description
