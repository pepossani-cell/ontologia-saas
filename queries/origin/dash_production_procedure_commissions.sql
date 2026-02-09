select
    ID,
    AMOUNT,
    CLINIC_ID,
    PROCEDURE_TYPE_ID,
    CREATED_AT,
    UPDATED_AT,
    USER_ID,
    __HEVO__DATABASE_NAME,
    __HEVO__SCHEMA_NAME,
    __HEVO__INGESTED_AT,
    __HEVO__LOADED_AT,
    PERCENTAGE
from capim_data.DASH_PRODUCTION.procedure_commissions
