{{
  config(
    materialized='table',
    contract={'enforced': true}
  )
}}

{#
    Staging model for Instacart products data.
    Standardizes product information and hierarchy.
#}

WITH source_products AS (
    SELECT 
        product_id,
        product_name,
        aisle_id,
        department_id,
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM {{ source('bronze', 'products') }}
),

standardized_products AS (
    SELECT 
        -- Surrogate key
        {{ dbt_utils.generate_surrogate_key(['product_id']) }} AS product_sk,
        
        -- Natural key
        CAST(product_id AS VARCHAR) AS product_id,
        
        -- Product details
        TRIM(product_name) AS product_name,
        CAST(aisle_id AS VARCHAR) AS aisle_id,
        CAST(department_id AS VARCHAR) AS department_id,
        
        -- Clean product name for analytics
        LOWER(TRIM(product_name)) AS product_name_clean,
        
        -- Extract product attributes (simple rules for demo)
        CASE 
            WHEN LOWER(product_name) LIKE '%organic%' THEN TRUE
            ELSE FALSE
        END AS is_organic,
        
        CASE 
            WHEN LOWER(product_name) LIKE '%low fat%' OR LOWER(product_name) LIKE '%light%' THEN TRUE
            ELSE FALSE
        END AS is_low_fat,
        
        -- Metadata
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM source_products
)

SELECT 
    product_sk,
    product_id,
    product_name,
    product_name_clean,
    aisle_id,
    department_id,
    is_organic,
    is_low_fat,
    ingest_ts,
    source_file,
    source_name,
    hash_raw
FROM standardized_products