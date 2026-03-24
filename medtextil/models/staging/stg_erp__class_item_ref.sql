-- stg_erp__class_item_ref.sql
-- Staging model for class_item_ref: maps items to color/design references.
-- Coverage analysis used in CLEAN-014.

with source as (
    select * from {{ source('erp', 'erp_class_item_ref') }}
),

renamed as (
    select
        trim(it_codigo)         as item_code,
        trim(cod_refer)         as color_reference_code,
        trim(class_design_id)   as design_classification_id

    from source
    where trim(it_codigo) != ''
)

select * from renamed
