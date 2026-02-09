

with
    source_dash_observations as (

        select
            /* Primary Key */
            o.id as observation_id,

            /* Foreign keys and IDs */
            o.clinic_id,
            o.patient_id,
            o.user_id,

            /* Timestamps */
            dateadd('hour', -3, o.created_at) as observation_created_at,
            dateadd('hour', -3, o.updated_at) as observation_updated_at,
            dateadd('hour', -3, o.discarded_at) as observation_discarded_at,

            /* folder information */
            o.comments as observations_comments

        from capim_data.DASH_PRODUCTION.observations as o

    )

select * from source_dash_observations