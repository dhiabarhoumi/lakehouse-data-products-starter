{{
  config(
    materialized='table'
  )
}}

{# Simple staging models for aisles and departments #}

SELECT 
    {{ dbt_utils.generate_surrogate_key(['aisle_id']) }} AS aisle_sk,
    CAST(aisle_id AS VARCHAR) AS aisle_id,
    TRIM(aisle) AS aisle_name,
    ingest_ts,
    source_file,
    source_name,
    hash_raw
FROM {{ source('bronze', 'aisles') }}