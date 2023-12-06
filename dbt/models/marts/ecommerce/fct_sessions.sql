{{
  config(
    materialized='table'
  )
}}

{#
    Session facts table aggregating web events into sessions.
    One row per session with key metrics and attribution.
#}

WITH session_events AS (
    SELECT 
        session_id,
        user_id,
        session_start_time,
        session_date,
        
        -- Session metrics
        COUNT(*) AS total_events,
        COUNT(DISTINCT item_id) AS unique_items_viewed,
        
        -- Event type counts
        SUM(CASE WHEN event_type = 'view' THEN 1 ELSE 0 END) AS view_events,
        SUM(CASE WHEN event_type = 'cart' THEN 1 ELSE 0 END) AS cart_events,
        SUM(CASE WHEN event_type = 'purchase' THEN 1 ELSE 0 END) AS purchase_events,
        
        -- Session timing
        MIN(event_time_utc) AS session_start,
        MAX(event_time_utc) AS session_end,
        
        -- First and last events
        FIRST_VALUE(item_id) OVER (
            PARTITION BY session_id 
            ORDER BY event_time_utc
        ) AS first_item_viewed,
        LAST_VALUE(item_id) OVER (
            PARTITION BY session_id 
            ORDER BY event_time_utc
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS last_item_interacted,
        
        -- Conversion flags
        MAX(CASE WHEN event_type = 'purchase' THEN 1 ELSE 0 END) AS converted_session,
        MAX(CASE WHEN event_type = 'cart' THEN 1 ELSE 0 END) AS cart_session
        
    FROM {{ ref('stg_events') }}
    WHERE session_id IS NOT NULL
    GROUP BY 1,2,3,4
),

session_metrics AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(['session_id']) }} AS session_sk,
        session_id,
        user_id,
        session_start AS session_start_time,
        session_end AS session_end_time,
        CAST(session_start AS DATE) AS session_date,
        
        -- Duration
        EXTRACT(EPOCH FROM (session_end - session_start)) / 60.0 AS session_duration_minutes,
        
        -- Event counts
        total_events,
        view_events,
        cart_events, 
        purchase_events,
        unique_items_viewed,
        
        -- Items
        first_item_viewed,
        last_item_interacted,
        
        -- Conversion flags
        CASE WHEN converted_session = 1 THEN TRUE ELSE FALSE END AS is_converted_session,
        CASE WHEN cart_session = 1 THEN TRUE ELSE FALSE END AS has_cart_activity,
        
        -- Session quality
        CASE 
            WHEN total_events >= 5 AND session_duration_minutes >= 2 THEN 'engaged'
            WHEN total_events >= 2 OR session_duration_minutes >= 1 THEN 'active'
            ELSE 'bounce'
        END AS session_quality,
        
        -- Attribution (simplified for demo)
        'direct' AS traffic_source,  -- Would come from UTM parameters in real data
        'none' AS campaign,
        'organic' AS medium,
        
        CURRENT_TIMESTAMP AS created_at
        
    FROM session_events
)

SELECT * FROM session_metrics