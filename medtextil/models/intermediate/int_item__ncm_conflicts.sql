-- int_item__ncm_conflicts.sql
-- CLEAN-001: Identifies items with the same description but different NCM codes.
-- Products sharing a description must have ONE canonical NCM for fiscal compliance.
-- A divergent NCM on a fiscal document (nota fiscal) can trigger tax audits.

with items as (
    select * from {{ ref('stg_erp__item') }}
    where ncm_code is not null
      and ncm_code != ''
),

-- Find all descriptions that appear with more than one distinct NCM
desc_ncm_variants as (
    select
        item_description,
        count(distinct ncm_code)        as distinct_ncm_count,
        count(*)                        as total_items,
        -- aggregate all NCMs and codes for review
        string_agg(ncm_code, ' | ' order by ncm_code)       as ncm_codes_found,
        string_agg(item_code, ' | ' order by item_code)     as item_codes,
        string_agg(family_code, ' | ' order by item_code)   as family_codes

    from items
    group by item_description
    having count(distinct ncm_code) > 1
),

-- Join back to get one row per item in conflict
conflicting_items as (
    select
        i.item_code,
        i.item_description,
        i.ncm_code,
        i.family_code,
        i.inventory_group_code,
        i.obsolescence_flag,
        v.distinct_ncm_count,
        v.total_items          as items_sharing_description,
        v.ncm_codes_found,
        v.item_codes           as all_conflicting_item_codes
    from items i
    inner join desc_ncm_variants v
        on i.item_description = v.item_description
)

select
    'CLEAN-001'             as issue_id,
    'critical'              as severity,
    'NCM conflict'          as issue_type,
    item_code,
    item_description,
    ncm_code,
    family_code,
    inventory_group_code,
    obsolescence_flag,
    distinct_ncm_count,
    items_sharing_description,
    ncm_codes_found,
    all_conflicting_item_codes
from conflicting_items
order by item_description, item_code
