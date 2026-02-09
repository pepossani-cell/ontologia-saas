

with source_dash_patients as (

    select
        /* Primary Key */
        p.id as patient_id,

        /* Foreign keys and IDs */
        p.clinic_id,

        /* Timestamps */
        dateadd('hour', -3, p.created_at) as patient_created_at,
        dateadd('hour', -3, p.updated_at) as patient_updated_at,
        dateadd('hour', -3, p.discarded_at) as patient_discarded_at,

        /* Patient information (raw) */
        p.birthdate as patient_birthdate_raw,
        p.gender as patient_gender_raw,
        p.marital_status,
        p.health_plan,
        p.state as patient_uf,
        p.city as patient_city,
        p.creation_source as patient_creation_source_raw,

        /* Patient information (derived / non-PII) */
        iff(
            p.birthdate is null
            or p.birthdate < '1900-01-01'::date
            or p.birthdate > current_date(),
            null,
            p.birthdate
        ) as patient_birthdate,

        (
            p.birthdate is not null
            and (p.birthdate < '1900-01-01'::date or p.birthdate > current_date())
        ) as is_patient_birthdate_invalid,

        case
            when p.gender is null then 'unknown'
            when p.gender in ('male', 'female') then p.gender
            else 'other'
        end as patient_gender_group,

        case
            when p.creation_source is null then 'unknown'
            when p.creation_source in (
                'csv_upload',
                'calendar',
                'patients_module',
                'home',
                'financial_control',
                'artificial_intelligence',
                'tutorial',
                'self_appointment_link',
                'calculator',
                'documents'
            ) then p.creation_source
            else 'other'
        end as patient_creation_source_group,

        case
            when p.creation_source is null then 'unknown'
            when p.creation_source = 'csv_upload' then 'import'
            when p.creation_source in ('calendar', 'artificial_intelligence') then 'auto'
            when p.creation_source in (
                'patients_module',
                'home',
                'tutorial',
                'self_appointment_link',
                'calculator',
                'documents',
                'financial_control'
            ) then 'organic'
            else 'other'
        end as patient_creation_source_kind,

        patient_creation_source_kind = 'import' as is_patient_creation_source_import,

        /* Channel: especialmente útil para distinguir "via agenda" vs "fora da agenda" */
        case
            when p.creation_source in ('calendar', 'self_appointment_link') then 'agenda'
            when p.creation_source = 'csv_upload' then 'import'
            when p.creation_source in ('patients_module', 'home') then 'patients_module'
            when p.creation_source = 'artificial_intelligence' then 'ai'
            when p.creation_source is null then 'unknown'
            else 'other'
        end as patient_creation_channel,

        patient_creation_channel = 'agenda' as is_patient_created_via_agenda,

        /* Booleans */
        p.discarded_at is not null as is_patient_discarded

    from capim_data.DASH_PRODUCTION.patients as p
)

select *
from source_dash_patients
