{{
  config(
    materialized='table'
  )
}}

{#
    Order facts table with one row per completed order.
    Includes order metrics, customer context, and derived attributes.
#}

WITH order_base AS (
    SELECT 
        o.order_sk,
        o.order_id,
        o.user_id,
        o.order_date,
        o.order_timestamp,
        o.order_dow,
        o.order_hour_of_day,
        o.days_since_prior_order,
        o.customer_order_sequence
    FROM {{ ref('stg_orders') }} o
),

order_products AS (
    SELECT 
        op.order_id,
        COUNT(*) AS item_count,
        COUNT(DISTINCT op.product_id) AS unique_product_count,
        SUM(CASE WHEN op.is_reordered THEN 1 ELSE 0 END) AS reordered_item_count,
        
        -- Calculate synthetic revenue (would be real in production)
        -- Using simple rules based on product characteristics
        SUM(
            CASE 
                WHEN p.is_organic THEN 8.99
                WHEN p.product_name LIKE '%Cheese%' THEN 6.49
                WHEN p.product_name LIKE '%Banana%' THEN 2.99
                WHEN p.product_name LIKE '%Milk%' THEN 4.29
                ELSE 5.99
            END
        ) AS total_amount,
        
        -- Product mix
        SUM(CASE WHEN p.is_organic THEN 1 ELSE 0 END) AS organic_item_count,
        
        -- Department distribution
        SUM(CASE WHEN d.department_name = 'produce' THEN 1 ELSE 0 END) AS produce_items,
        SUM(CASE WHEN d.department_name = 'dairy eggs' THEN 1 ELSE 0 END) AS dairy_items,
        SUM(CASE WHEN d.department_name = 'beverages' THEN 1 ELSE 0 END) AS beverage_items
        
    FROM {{ ref('stg_order_products') }} op
    LEFT JOIN {{ ref('stg_products') }} p ON op.product_id = p.product_id  
    LEFT JOIN {{ ref('stg_aisles') }} a ON p.aisle_id = a.aisle_id
    LEFT JOIN {{ ref('stg_departments') }} d ON p.department_id = d.department_id
    GROUP BY op.order_id
),

order_facts AS (
    SELECT 
        ob.order_sk,
        ob.order_id,
        ob.user_id,
        ob.order_date,
        ob.order_timestamp,
        ob.order_dow,
        ob.order_hour_of_day,
        ob.days_since_prior_order,
        ob.customer_order_sequence,
        
        -- Order metrics
        op.item_count,
        op.unique_product_count,
        op.total_amount,
        op.reordered_item_count,
        op.organic_item_count,
        
        -- Department distribution
        op.produce_items,
        op.dairy_items,
        op.beverage_items,
        
        -- Calculated metrics
        ROUND(op.total_amount / NULLIF(op.item_count, 0), 2) AS avg_item_price,
        ROUND(op.reordered_item_count::DECIMAL / NULLIF(op.item_count, 0), 3) AS reorder_rate,
        ROUND(op.organic_item_count::DECIMAL / NULLIF(op.item_count, 0), 3) AS organic_rate,
        
        -- Order timing
        CASE 
            WHEN ob.order_hour_of_day BETWEEN 6 AND 11 THEN 'morning'
            WHEN ob.order_hour_of_day BETWEEN 12 AND 17 THEN 'afternoon'  
            WHEN ob.order_hour_of_day BETWEEN 18 AND 22 THEN 'evening'
            ELSE 'night'
        END AS time_of_day_category,
        
        CASE 
            WHEN ob.order_dow IN (0, 6) THEN 'weekend'
            ELSE 'weekday'
        END AS day_type,
        
        -- Customer behavior
        CASE 
            WHEN ob.customer_order_sequence = 1 THEN 'first_order'
            WHEN ob.customer_order_sequence <= 5 THEN 'new_customer'
            WHEN ob.customer_order_sequence <= 20 THEN 'regular_customer'
            ELSE 'loyal_customer'
        END AS customer_segment,
        
        -- Order size
        CASE 
            WHEN op.item_count <= 5 THEN 'small'
            WHEN op.item_count <= 15 THEN 'medium'
            WHEN op.item_count <= 30 THEN 'large'
            ELSE 'bulk'
        END AS order_size_category,
        
        CURRENT_TIMESTAMP AS created_at
        
    FROM order_base ob
    LEFT JOIN order_products op ON ob.order_id = op.order_id
    WHERE op.order_id IS NOT NULL  -- Filter out orders without products
)

SELECT * FROM order_facts