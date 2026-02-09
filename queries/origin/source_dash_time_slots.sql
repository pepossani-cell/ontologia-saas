

with
    source_dash_time_slots as (

        select
            /* Primary Key */
            t.id as time_slot_id,
            /* Foreign keys and IDs */
            t.clinic_id,
            t.patient_id,
            t.user_id,
            t.deal_id,
            t.self_appointment_link_id,
            t.recurring_event_id,

            /* Timestamps */
            dateadd('hour', -3, t.created_at) as time_slot_created_at,
            dateadd('hour', -3, t.updated_at) as time_slot_updated_at,
            dateadd('hour', -3, t.start_date) as time_slot_start_date_at,
            dateadd('hour', -3, t.end_date) as time_slot_end_date_at,
            dateadd('hour', -3, t.discarded_at) as time_slot_discarded_at,

            timediff(minutes, t.start_date,  t.end_date) as time_slot_duration_in_minutes,

            /* Time slot information */
            t.all_day as is_all_day,
            t.status as time_slot_status,
            t.event_kind,
            t.created_by as time_slot_created_by,
            t.should_generate_reminder as should_generate_reminder,
            t.recurrence_metadata,

            t.status = 'pending' as is_time_slot_pending,
            t.status = 'confirmed' as is_time_slot_confirmed,
            t.status = 'canceled' as is_time_slot_canceled,
            t.discarded_at is not null as is_time_slot_discarded,
            t.event_kind = 'appointment' as is_time_slot_appointment,
            t.event_kind = 'birthday' as is_time_slot_birthday,
            t.event_kind = 'blocked' as is_time_slot_blocked,

            t.title as time_slot_description,
            t.observations as time_slot_observations,

            /* Attendance */
            t.attended as time_slot_attendance


        from capim_data.DASH_PRODUCTION.time_slots as t

    )

select * from source_dash_time_slots