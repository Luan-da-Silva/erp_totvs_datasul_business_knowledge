-- mart_audit__dq_summary.sql
-- Executive summary of data quality issues by CLEAN-xxx ID.
-- One row per issue category. Provides counts for stakeholder reporting
-- and tracks which issues have been remediated.

{{ config(materialized='table') }}

with issue_counts as (
    -- Aggregate only by issue_id to ensure one row per CLEAN-xxx in the summary.
    -- Some issues (e.g. CLEAN-003) have multiple issue_type sub-labels
    -- (truncated ghost / canonical) that must be collapsed into a single count.
    select
        issue_id,
        count(distinct item_code)   as affected_items,
        count(*)                    as total_flags

    from {{ ref('mart_audit__data_quality_issues') }}
    group by issue_id
),

-- Static metadata per issue (description + recommended action summary)
issue_metadata as (
    select * from (
        values
            ('CLEAN-001', '[CRITICAL] critical', 'NCM conflict',
             'Same product with multiple NCM codes -- fiscal compliance risk.',
             'Confirm correct NCM with fiscal team; unify to single it-codigo.'),
            ('CLEAN-002', '[CRITICAL] critical', 'fixed asset in inventory',
             '33 fixed assets (vehicles, IT equipment, furniture) registered as stock items.',
             'Migrate to fixed assets module; inactivate in item catalog.'),
            ('CLEAN-003', '[CRITICAL] critical', 'truncated code - ghost',
             '3 pairs with 5-digit ghost codes alongside correct 6-digit codes.',
             'Migrate all links to 6-digit code; inactivate 5-digit ghosts.'),
            ('CLEAN-004', '[CRITICAL] critical', 'exact duplicate',
             '27 groups with 31 excess records sharing identical descriptions.',
             'Identify canonical code per group; redirect all transactional links.'),
            ('CLEAN-005', '[CRITICAL] critical', 'wrong inventory group',
             'Fiber/yarn items incorrectly classified under ge=60 (finished fabrics).',
             'After CLEAN-003/004: correct ge-codigo from 60 to 10.'),
            ('CLEAN-006', '[WARNING] warning', 'canteen item in product catalog',
             '82 food/beverage items in the textile product catalog.',
             'Inactivate food/beverages; keep basic hygiene supplies if needed.'),
            ('CLEAN-007', '[WARNING] warning', 'construction item in textile catalog',
             '2 ceramic tile items (NCM 69089000) in ge=60 / family 89.',
             'Inactivate items; consider removing family 89 from familia table.'),
            ('CLEAN-008', '[WARNING] warning', 'fragmented family',
             '14 fabric types split across multiple family codes (~40 redundant codes).',
             'Consolidate to canonical code per type; update item.fm-codigo for all linked items.'),
            ('CLEAN-009', '[WARNING] warning', 'item in wrong family',
             '1,950 fabric items (67% of ge=60) with description != family name.',
             'Export list for commercial team review; reclassify using item code prefix as guide.'),
            ('CLEAN-010', '[WARNING] warning', 'roman series split across families',
             '8 annual product series (I/II/III...) split across different families.',
             'Consolidate each series to one family; priority: RENDA GUIPIR, ALFAIATARIA TOSCANA.'),
            ('CLEAN-011', '[WARNING] warning', 'item code prefix vs family mismatch',
             '~25 items where first 3 digits of it-codigo != fm-codigo.',
             'Use code prefix as guide for correct family; reclassify accordingly.'),
            ('CLEAN-012', '[WARNING] warning', 'cross-group duplicate',
             '~6 products existing in two different ge-codigo groups.',
             'Determine correct group; inactivate duplicate; check saldo-estoq first.'),
            ('CLEAN-013', '[WARNING] warning', 'ge50 item with ge60 duplicate',
             '792 items in ge=50 with ambiguous classification; some are ge=60 duplicates.',
             'Clarify ge=50 business meaning with planning; inactivate confirmed duplicates.'),
            ('CLEAN-014', '[INFO] info', 'no color reference',
             '2,695 fabric items (96.5%) with no entry in class_item_ref.',
             'Populate class_item_ref for commercially active items; check cod-refer usage.'),
            ('CLEAN-015', '[INFO] info', 'truncated legacy description field',
             'Virtually all items have truncated descricao-1; desc-item is the canonical field.',
             'Standardize all queries/reports to use desc-item. Deprecate descricao-1.')
    ) t(issue_id, severity_label, issue_type_label, problem_description, recommended_action)
),

summary as (
    select
        m.issue_id,
        m.severity_label                                as severity,
        m.issue_type_label                              as issue_type,
        m.problem_description,
        coalesce(c.affected_items, 0)                   as affected_items,
        coalesce(c.total_flags, 0)                      as total_flags,
        m.recommended_action,
        -- Execution order per SQL Agent recommendation
        case m.issue_id
            when 'CLEAN-001' then 1
            when 'CLEAN-003' then 2
            when 'CLEAN-004' then 3
            when 'CLEAN-005' then 4
            when 'CLEAN-002' then 5
            when 'CLEAN-006' then 6
            when 'CLEAN-007' then 7
            when 'CLEAN-008' then 8
            when 'CLEAN-009' then 9
            when 'CLEAN-010' then 10
            when 'CLEAN-011' then 11
            when 'CLEAN-012' then 12
            when 'CLEAN-013' then 13
            when 'CLEAN-014' then 14
            when 'CLEAN-015' then 15
        end                                             as recommended_execution_order

    from issue_metadata m
    left join issue_counts c
        on c.issue_id = m.issue_id
)

select * from summary
order by recommended_execution_order
