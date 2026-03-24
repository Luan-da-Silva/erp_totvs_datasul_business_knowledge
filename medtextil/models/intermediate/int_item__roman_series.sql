-- int_item__roman_series.sql
-- CLEAN-010: Product series marked with Roman numerals (I, II, III...) represent
-- the same base fabric in successive annual collections. The base fabric + all
-- its annual editions must stay in the same family for trend analysis.
-- 8 series have editions split across different families.

with items as (
    select * from {{ ref('stg_erp__item') }}
    where inventory_group_code = '60'  -- finished fabrics
),

families as (
    select * from {{ ref('stg_erp__familia') }}
),

-- Extract the base name by stripping trailing Roman numerals
-- Pattern: remove " I", " II", " III" ... " XXIX" before " IMP" or end of string
items_with_base as (
    select
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        -- Remove Roman numeral suffix (I through XXIX) before " IMP" or at end
        trim(
            regexp_replace(
                item_description,
                ' (XXIX|XXVIII|XXVII|XXVI|XXV|XXIV|XXIII|XXII|XXI|XX|XIX|XVIII|XVII|XVI|XV|XIV|XIII|XII|XI|X|IX|VIII|VII|VI|V|IV|III|II|I)( IMP| $|$)',
                '\2'
            )
        )   as base_description

    from items
),

-- Find base descriptions that appear in more than one family
series_with_multiple_families as (
    select
        base_description,
        count(distinct family_code)                                     as family_count,
        string_agg(distinct family_code, ' | ' order by family_code)   as all_family_codes,
        count(*)                                                        as total_editions

    from items_with_base
    group by base_description
    having count(distinct family_code) > 1
       and count(*) > 1  -- must have at least 2 items (the series)
),

-- Flag each item that is part of a fragmented series
fragmented_series_items as (
    select
        'CLEAN-010'                     as issue_id,
        'warning'                       as severity,
        'roman series split across families' as issue_type,
        i.item_code,
        i.item_description,
        i.base_description,
        i.family_code,
        f.family_description,
        i.inventory_group_code,
        s.family_count              as families_in_series,
        s.total_editions,
        s.all_family_codes,
        -- The first (lowest) family code in the series is suggested canonical
        split_part(s.all_family_codes, ' | ', 1) as suggested_canonical_family

    from items_with_base i
    inner join series_with_multiple_families s
        on i.base_description = s.base_description
    left join families f on f.family_code = i.family_code
)

select * from fragmented_series_items
order by base_description, item_description
