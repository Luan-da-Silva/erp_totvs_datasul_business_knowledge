-- stg_erp__item.sql
-- Staging model for the TOTVS/Datasul item (product) master catalog.
-- Selects only the columns relevant to data quality and cleaning analysis.
-- All source columns are VARCHAR (SQLite backend) -- casting is explicit here.

with source as (
    select * from {{ source('erp', 'erp_item') }}
),

renamed as (
    select
        -- primary key
        trim("it-codigo")          as item_code,

        -- descriptions
        trim("desc-item")          as item_description,
        trim("descricao-1")        as short_description_truncated,
        trim("descricao-2")        as short_description_overflow,

        -- classification
        trim("ge-codigo")          as inventory_group_code,
        trim("fm-codigo")          as family_code,
        trim("class-fiscal")       as ncm_code,

        -- status
        trim("cod-obsoleto")       as obsolescence_flag,
        nullif(trim("data-obsol"), 'NULL')  as obsolescence_date_raw,
        nullif(trim("data-implant"), 'NULL') as created_date_raw,

        -- measures
        trim("un")                 as unit_of_measure,
        nullif(trim("peso-liquido"), '')    as net_weight_raw,

        -- derived helpers for quality checks
        length(trim("it-codigo"))  as item_code_length,
        -- convention: first 3 digits of it-codigo should match fm-codigo
        left(trim("it-codigo"), 3) as item_code_prefix

    from source
    -- exclude the blank "ghost" item with empty it-codigo
    where trim("it-codigo") != ''
)

select * from renamed
