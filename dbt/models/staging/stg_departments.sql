{{
  config(
    materialized='table'
  )
}}

SELECT 
    {{ dbt_utils.generate_surrogate_key(['department_id']) }} AS department_sk,
    CAST(department_id AS VARCHAR) AS department_id,
    TRIM(department) AS department_name,
    ingest_ts,
    source_file,
    source_name,
    hash_raw
FROM {{ source('bronze', 'departments') }}