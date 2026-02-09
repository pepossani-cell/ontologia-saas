

with
    source_dash_procedure_types as (

        select
            /* Primary Key */
            p.id as procedure_type_id,

            /* Foreign keys and IDs */
            p.code as procedure_type_code,
            p.clinic_id,

            /* Timestamps */
            dateadd('hour', -3, p.created_at) as procedure_type_created_at,
            dateadd('hour', -3, p.updated_at) as procedure_type_updated_at,
            dateadd('hour', -3, p.discarded_at) as procedure_type_discarded_at,

            /* Procedure information */
            p.name as procedure_type_name,
            p.base_value as procedure_type_base_value


        from capim_data.DASH_PRODUCTION.procedure_types as p

    )

select * from source_dash_procedure_types