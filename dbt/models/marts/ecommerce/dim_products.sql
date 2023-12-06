{{
  config(
    materialized='table'
  )
}}

{#
    Product dimension with hierarchy and enriched attributes.
    One row per product with category information and performance metrics.
#}

WITH product_base AS (
    SELECT 
        p.product_sk,
        p.product_id,
        p.product_name,
        p.product_name_clean,
        p.is_organic,
        p.is_low_fat,
        
        -- Category hierarchy
        a.aisle_id,
        a.aisle_name,
        d.department_id,
        d.department_name
        
    FROM {{ ref('stg_products') }} p
    LEFT JOIN {{ ref('stg_aisles') }} a ON p.aisle_id = a.aisle_id
    LEFT JOIN {{ ref('stg_departments') }} d ON p.department_id = d.department_id
),

product_metrics AS (
    SELECT 
        op.product_id,
        COUNT(DISTINCT op.order_id) AS total_orders_containing_product,
        SUM(CASE WHEN op.is_reordered THEN 1 ELSE 0 END) AS total_reorders,
        COUNT(*) AS total_times_ordered
    FROM {{ ref('stg_order_products') }} op
    GROUP BY op.product_id
),

product_events AS (
    SELECT 
        item_id AS product_id,
        COUNT(*) AS total_views,
        COUNT(DISTINCT user_id) AS unique_viewers,
        SUM(CASE WHEN event_type = 'cart' THEN 1 ELSE 0 END) AS total_cart_adds,
        SUM(CASE WHEN event_type = 'purchase' THEN 1 ELSE 0 END) AS total_purchases
    FROM {{ ref('stg_events') }}
    GROUP BY item_id
),

product_enriched AS (
    SELECT 
        pb.product_sk,
        pb.product_id,
        pb.product_name,
        pb.product_name_clean,
        pb.is_organic,
        pb.is_low_fat,
        
        -- Hierarchy
        pb.aisle_id,
        pb.aisle_name,
        pb.department_id,
        pb.department_name,
        
        -- Order metrics
        COALESCE(pm.total_orders_containing_product, 0) AS orders_containing_product,
        COALESCE(pm.total_times_ordered, 0) AS times_ordered,
        COALESCE(pm.total_reorders, 0) AS reorder_count,
        
        -- Web event metrics
        COALESCE(pe.total_views, 0) AS total_views,
        COALESCE(pe.unique_viewers, 0) AS unique_viewers,
        COALESCE(pe.total_cart_adds, 0) AS cart_adds,
        COALESCE(pe.total_purchases, 0) AS purchase_events,
        
        -- Calculated rates
        ROUND(
            pm.total_reorders::DECIMAL / NULLIF(pm.total_times_ordered, 0), 3
        ) AS reorder_rate,
        
        ROUND(
            pe.total_cart_adds::DECIMAL / NULLIF(pe.total_views, 0), 3
        ) AS view_to_cart_rate,
        
        ROUND(
            pe.total_purchases::DECIMAL / NULLIF(pe.total_cart_adds, 0), 3
        ) AS cart_to_purchase_rate,
        
        ROUND(
            pe.total_purchases::DECIMAL / NULLIF(pe.total_views, 0), 3
        ) AS view_to_purchase_rate,
        
        -- Product categorization
        CASE 
            WHEN pb.product_name_clean LIKE '%organic%' THEN 'organic'
            WHEN pb.product_name_clean LIKE '%natural%' THEN 'natural'
            ELSE 'conventional'
        END AS product_type,
        
        CASE 
            WHEN pb.product_name_clean LIKE ANY (ARRAY['%milk%', '%cheese%', '%yogurt%', '%butter%']) THEN 'dairy'
            WHEN pb.product_name_clean LIKE ANY (ARRAY['%apple%', '%banana%', '%orange%', '%berry%']) THEN 'fruit'
            WHEN pb.product_name_clean LIKE ANY (ARRAY['%bread%', '%pasta%', '%rice%', '%cereal%']) THEN 'grains'
            WHEN pb.product_name_clean LIKE ANY (ARRAY['%chicken%', '%beef%', '%fish%', '%meat%']) THEN 'protein'
            ELSE 'other'
        END AS food_category,
        
        -- Performance tiers
        CASE 
            WHEN COALESCE(pm.total_orders_containing_product, 0) >= 100 THEN 'high_demand'
            WHEN COALESCE(pm.total_orders_containing_product, 0) >= 50 THEN 'medium_demand'
            WHEN COALESCE(pm.total_orders_containing_product, 0) >= 10 THEN 'low_demand'
            ELSE 'minimal_demand'
        END AS demand_tier,
        
        -- Web performance
        CASE 
            WHEN COALESCE(pe.total_views, 0) >= 1000 THEN 'high_traffic'
            WHEN COALESCE(pe.total_views, 0) >= 100 THEN 'medium_traffic'
            WHEN COALESCE(pe.total_views, 0) >= 10 THEN 'low_traffic'
            ELSE 'minimal_traffic'
        END AS traffic_tier,
        
        CURRENT_TIMESTAMP AS created_at
        
    FROM product_base pb
    LEFT JOIN product_metrics pm ON pb.product_id = pm.product_id
    LEFT JOIN product_events pe ON pb.product_id = pe.product_id
)

SELECT * FROM product_enriched