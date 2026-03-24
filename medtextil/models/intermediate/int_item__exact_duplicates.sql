-- int_item__exact_duplicates.sql
-- CLEAN-004: Items with exactly identical descriptions (desc-item) but different
-- it-codigo values. This fragments sales history, stock levels, and order history.
-- 27 description groups with 31 excess records identified.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

-- Find all descriptions with more than one item code
duplicate_groups as (
    select
        item_description,
        count(*)                                            as item_count,
        string_agg(item_code, ' | ' order by item_code)    as all_item_codes,
        string_agg(inventory_group_code, ' | ' order by item_code) as all_ge_codes,
        string_agg(family_code, ' | ' order by item_code)  as all_family_codes,
        string_agg(ncm_code, ' | ' order by item_code)     as all_ncm_codes,
        -- are there conflicting NCMs within this group?
        count(distinct nullif(ncm_code, '')) > 1           as has_ncm_conflict,
        -- are there conflicting groups within this group?
        count(distinct inventory_group_code) > 1           as has_group_conflict

    from items
    group by item_description
    having count(*) > 1
),

-- One row per duplicate item, with group context
duplicate_items as (
    select
        'CLEAN-004'             as issue_id,
        'critical'              as severity,
        'exact duplicate'       as issue_type,
        i.item_code,
        i.item_description,
        i.ncm_code,
        i.family_code,
        i.inventory_group_code,
        i.obsolescence_flag,
        d.item_count            as items_in_group,
        d.all_item_codes,
        d.all_ge_codes,
        d.all_ncm_codes,
        d.has_ncm_conflict,
        d.has_group_conflict

    from items i
    inner join duplicate_groups d
        on i.item_description = d.item_description
)

select * from duplicate_items
order by item_description, item_code
