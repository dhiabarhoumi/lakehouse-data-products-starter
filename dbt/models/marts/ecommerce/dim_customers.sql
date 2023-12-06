{{
  config(
    materialized='table'
  )
}}

{#
    Customer dimension table with aggregated customer attributes and segments.
    One row per customer with lifetime metrics and current status.
#}

WITH customer_orders AS (
    SELECT 
        user_id,
        COUNT(*) AS total_orders,
        SUM(total_amount) AS lifetime_value,
        SUM(item_count) AS total_items_purchased,
        AVG(total_amount) AS avg_order_value,
        AVG(item_count) AS avg_items_per_order,
        
        -- Timing
        MIN(order_date) AS first_order_date,
        MAX(order_date) AS last_order_date,
        
        -- Product preferences
        SUM(organic_item_count) AS total_organic_items,
        SUM(produce_items) AS total_produce_items,
        SUM(dairy_items) AS total_dairy_items,
        SUM(beverage_items) AS total_beverage_items,
        
        -- Behavior patterns
        AVG(reorder_rate) AS avg_reorder_rate,
        AVG(
            CASE WHEN days_since_prior_order IS NOT NULL 
            THEN days_since_prior_order 
            ELSE NULL END
        ) AS avg_days_between_orders,
        
        -- Timing preferences
        MODE() WITHIN GROUP (ORDER BY order_dow) AS preferred_order_dow,
        MODE() WITHIN GROUP (ORDER BY time_of_day_category) AS preferred_time_of_day
        
    FROM {{ ref('fct_orders') }}
    GROUP BY user_id
),

customer_sessions AS (
    SELECT 
        user_id,
        COUNT(*) AS total_sessions,
        SUM(CASE WHEN is_converted_session THEN 1 ELSE 0 END) AS converted_sessions,
        AVG(session_duration_minutes) AS avg_session_duration,
        AVG(total_events) AS avg_events_per_session,
        MAX(session_date) AS last_session_date
    FROM {{ ref('fct_sessions') }}
    GROUP BY user_id
),

customer_metrics AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(['co.user_id']) }} AS customer_sk,
        co.user_id,
        
        -- Order metrics
        co.total_orders,
        co.lifetime_value,
        co.total_items_purchased,
        ROUND(co.avg_order_value, 2) AS avg_order_value,
        ROUND(co.avg_items_per_order, 1) AS avg_items_per_order,
        
        -- Dates
        co.first_order_date,
        co.last_order_date,
        CURRENT_DATE - co.last_order_date AS days_since_last_order,
        
        -- Product preferences  
        ROUND(co.total_organic_items::DECIMAL / NULLIF(co.total_items_purchased, 0), 3) AS organic_preference,
        ROUND(co.total_produce_items::DECIMAL / NULLIF(co.total_items_purchased, 0), 3) AS produce_preference,
        ROUND(co.avg_reorder_rate, 3) AS avg_reorder_rate,
        ROUND(co.avg_days_between_orders, 1) AS avg_days_between_orders,
        
        -- Timing preferences
        co.preferred_order_dow,
        co.preferred_time_of_day,
        
        -- Session metrics
        COALESCE(cs.total_sessions, 0) AS total_sessions,
        COALESCE(cs.converted_sessions, 0) AS converted_sessions,
        ROUND(
            cs.converted_sessions::DECIMAL / NULLIF(cs.total_sessions, 0), 3
        ) AS session_conversion_rate,
        ROUND(COALESCE(cs.avg_session_duration, 0), 1) AS avg_session_duration,
        
        -- Customer segments
        CASE 
            WHEN co.total_orders = 1 THEN 'one_time'
            WHEN co.total_orders <= 3 THEN 'new'
            WHEN co.total_orders <= 10 AND co.lifetime_value <= 200 THEN 'developing'
            WHEN co.total_orders <= 20 AND co.lifetime_value <= 500 THEN 'established'
            WHEN co.lifetime_value > 1000 THEN 'champion'
            ELSE 'loyal'
        END AS customer_segment,
        
        -- Recency status
        CASE 
            WHEN CURRENT_DATE - co.last_order_date <= 30 THEN 'active'
            WHEN CURRENT_DATE - co.last_order_date <= 90 THEN 'at_risk'
            WHEN CURRENT_DATE - co.last_order_date <= 180 THEN 'dormant'
            ELSE 'lost'
        END AS recency_status,
        
        -- Value tier
        CASE 
            WHEN co.lifetime_value >= 1000 THEN 'high_value'
            WHEN co.lifetime_value >= 500 THEN 'medium_value'
            WHEN co.lifetime_value >= 100 THEN 'low_value'
            ELSE 'minimal_value'
        END AS value_tier,
        
        -- Cohort (year-month of first order)
        DATE_TRUNC('month', co.first_order_date) AS cohort_month,
        
        CURRENT_TIMESTAMP AS created_at
        
    FROM customer_orders co
    LEFT JOIN customer_sessions cs ON co.user_id = cs.user_id
)

SELECT * FROM customer_metrics