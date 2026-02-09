select
  id,
  start_time,
  end_time,
  weekday,
  clinic_id,
  user_id,
  availability_id,
  created_at,
  updated_at,
  __hevo__database_name,
  __hevo__schema_name,
  __hevo__ingested_at,
  __hevo__loaded_at
from CAPIM_DATA.DASH_PRODUCTION.WORKING_INTERVALS;
