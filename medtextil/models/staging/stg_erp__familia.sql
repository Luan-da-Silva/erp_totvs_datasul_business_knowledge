-- stg_erp__familia.sql
-- Staging model for the TOTVS/Datasul familia (product family) master.
-- Families define the textile category (CREPE, MALHA, ALFAIATARIA, etc.)

with source as (
    select * from {{ source('erp', 'erp_familia') }}
),

renamed as (
    select
        trim("fm-codigo")       as family_code,
        trim(descricao)         as family_description,
        trim("class-fiscal")    as default_ncm_code,
        trim("un")              as unit_of_measure

    from source
    where trim("fm-codigo") != ''
)

select * from renamed
