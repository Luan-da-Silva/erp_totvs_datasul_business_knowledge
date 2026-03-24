-- int_item__description_field_usage.sql
-- CLEAN-015: descricao-1 is a legacy field truncated at ~30 chars (ERP limitation).
-- desc-item contains the full description and must be the standard for all queries.
-- This model documents the extent of truncation and validates desc-item completeness.

with items as (
    select * from {{ ref('stg_erp__item') }}
),

truncation_analysis as (
    select
        item_code,
        item_description                                                    as full_description,
        short_description_truncated,
        short_description_overflow,
        length(item_description)                                            as full_desc_length,
        length(short_description_truncated)                                 as trunc_desc_length,
        item_description != trim(short_description_truncated)               as descriptions_differ,
        -- Is descricao-1 truly truncated (not just a trimmed version of desc-item)?
        item_description like (short_description_truncated || '%')          as trunc_is_prefix_of_full,
        family_code,
        inventory_group_code,
        obsolescence_flag

    from items
    where short_description_truncated is not null
      and short_description_truncated != ''
),

flagged as (
    select
        'CLEAN-015'                                                         as issue_id,
        'info'                                                              as severity,
        'truncated legacy description field'                                as issue_type,
        item_code,
        full_description,
        short_description_truncated,
        short_description_overflow,
        full_desc_length,
        trunc_desc_length,
        descriptions_differ,
        trunc_is_prefix_of_full,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        case
            when descriptions_differ
            then 'Migrate all queries/reports to use desc-item. Field descricao-1 is truncated.'
            else 'descricao-1 matches desc-item (item name short enough)'
        end                                                                 as recommended_action

    from truncation_analysis
    -- Only flag items where the truncation actually matters (desc-1 != desc-item)
    where descriptions_differ
)

select * from flagged
order by full_desc_length desc, item_code
