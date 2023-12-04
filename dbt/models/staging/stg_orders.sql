{{
  config(
    materialized='table',
    contract={'enforced': true}
  )
}}

{#
    Staging model for Instacart orders data.
    Standardizes order information with synthetic timestamps for demo.
#}

WITH source_orders AS (
    SELECT 
        order_id,
        user_id,
        eval_set,
        order_number,
        order_dow,
        order_hour_of_day,
        days_since_prior_order,
        order_date,
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM {{ source('bronze', 'orders') }}
),

standardized_orders AS (
    SELECT 
        -- Surrogate key
        {{ dbt_utils.generate_surrogate_key(['order_id']) }} AS order_sk,
        
        -- Natural keys
        CAST(order_id AS VARCHAR) AS order_id,
        CAST(user_id AS VARCHAR) AS user_id,
        
        -- Order details
        order_number,
        eval_set,
        
        -- Timing
        CAST(order_date AS DATE) AS order_date,
        order_dow,
        order_hour_of_day,
        days_since_prior_order,
        
        -- Create synthetic order timestamp for demo
        CAST(order_date AS TIMESTAMP) + 
        INTERVAL '1 hour' * order_hour_of_day AS order_timestamp,
        
        -- Customer sequence
        ROW_NUMBER() OVER (
            PARTITION BY user_id 
            ORDER BY order_number
        ) AS customer_order_sequence,
        
        -- Metadata
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM source_orders
)

SELECT 
    order_sk,
    order_id,
    user_id,
    order_number,
    eval_set,
    order_date,
    order_timestamp,
    order_dow,
    order_hour_of_day,
    days_since_prior_order,
    customer_order_sequence,
    ingest_ts,
    source_file,
    source_name,
    hash_raw
FROM standardized_orders