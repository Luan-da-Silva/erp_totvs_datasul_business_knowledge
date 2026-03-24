-- mart_audit__data_quality_issues.sql
-- Consolidated data quality issue registry for MEDTEXTIL catalog.
-- One row per item per issue. Covers all 15 CLEAN-xxx roadmap items.
-- Use this table to track remediation progress and report to stakeholders.

{{ config(materialized='table') }}

with ncm_conflicts as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        ncm_codes_found     as detail_a,
        all_conflicting_item_codes as detail_b,
        null                as detail_c
    from {{ ref('int_item__ncm_conflicts') }}
),

fixed_assets as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        unit_of_measure     as detail_a,
        null                as detail_b,
        null                as detail_c
    from {{ ref('int_item__fixed_assets') }}
),

truncated_codes as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        paired_item_code    as detail_a,
        role                as detail_b,
        null                as detail_c
    from {{ ref('int_item__truncated_codes') }}
),

exact_duplicates as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        all_item_codes      as detail_a,
        cast(items_in_group as varchar) as detail_b,
        case when has_ncm_conflict then 'NCM conflict present' else null end as detail_c
    from {{ ref('int_item__exact_duplicates') }}
),

wrong_group as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        current_group       as inventory_group_code,
        obsolescence_flag,
        recommended_group   as detail_a,
        reason              as detail_b,
        null                as detail_c
    from {{ ref('int_item__wrong_group') }}
),

canteen_items as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        item_category       as detail_a,
        recommended_action  as detail_b,
        null                as detail_c
    from {{ ref('int_item__canteen_items') }}
),

construction_items as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        ncm_code            as detail_a,
        recommended_action  as detail_b,
        null                as detail_c
    from {{ ref('int_item__construction_items') }}
),

wrong_family as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        current_family_code as family_code,
        inventory_group_code,
        obsolescence_flag,
        current_family_name as detail_a,
        mismatch_type       as detail_b,
        null                as detail_c
    from {{ ref('int_item__wrong_family') }}
),

roman_series as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        null                as obsolescence_flag,
        base_description    as detail_a,
        family_description  as detail_b,
        suggested_canonical_family as detail_c
    from {{ ref('int_item__roman_series') }}
),

code_prefix_mismatch as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        current_family_code as family_code,
        inventory_group_code,
        obsolescence_flag,
        current_family_name     as detail_a,
        prefix_implied_family_name as detail_b,
        recommended_action  as detail_c
    from {{ ref('int_item__code_prefix_mismatch') }}
),

cross_group_duplicates as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        paired_item_code    as detail_a,
        paired_group_code   as detail_b,
        recommended_action  as detail_c
    from {{ ref('int_item__cross_group_duplicates') }}
),

ge50_classification as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        ge60_counterpart_code as detail_a,
        cast(has_ge60_duplicate as varchar) as detail_b,
        recommended_action  as detail_c
    from {{ ref('int_item__ge50_classification') }}
),

missing_color_ref as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        cast(color_ref_count as varchar) as detail_a,
        recommended_action  as detail_b,
        null                as detail_c
    from {{ ref('int_item__missing_color_ref') }}
),

description_field as (
    select
        issue_id,
        severity,
        issue_type,
        item_code,
        full_description    as item_description,
        family_code,
        inventory_group_code,
        obsolescence_flag,
        short_description_truncated as detail_a,
        cast(full_desc_length as varchar) as detail_b,
        recommended_action  as detail_c
    from {{ ref('int_item__description_field_usage') }}
),

all_issues as (
    select * from ncm_conflicts
    union all select * from fixed_assets
    union all select * from truncated_codes
    union all select * from exact_duplicates
    union all select * from wrong_group
    union all select * from canteen_items
    union all select * from construction_items
    union all select * from wrong_family
    union all select * from roman_series
    union all select * from code_prefix_mismatch
    union all select * from cross_group_duplicates
    union all select * from ge50_classification
    union all select * from missing_color_ref
    union all select * from description_field
)

select
    -- issue identity
    issue_id,
    severity,
    issue_type,

    -- item identity
    item_code,
    item_description,
    family_code,
    inventory_group_code,
    obsolescence_flag,

    -- issue details
    detail_a,
    detail_b,
    detail_c,

    -- remediation tracking
    false   as is_resolved,
    null    as resolved_by,
    null    as resolved_at,
    null    as resolution_notes

from all_issues
order by
    case severity
        when 'critical' then 1
        when 'warning'  then 2
        when 'info'     then 3
        else 4
    end,
    issue_id,
    item_code
