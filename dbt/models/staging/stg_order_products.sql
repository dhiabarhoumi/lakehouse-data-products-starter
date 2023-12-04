{{
  config(
    materialized='table'
  )
}}

SELECT 
    {{ dbt_utils.generate_surrogate_key(['order_id', 'product_id']) }} AS order_product_sk,
    CAST(order_id AS VARCHAR) AS order_id,
    CAST(product_id AS VARCHAR) AS product_id,
    add_to_cart_order,
    CASE WHEN reordered = 1 THEN TRUE ELSE FALSE END AS is_reordered,
    order_date,
    ingest_ts,
    source_file,
    source_name,
    hash_raw
FROM {{ source('bronze', 'order_products') }}