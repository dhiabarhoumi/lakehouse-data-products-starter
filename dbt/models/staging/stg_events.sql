{{ 
  config(
    materialized='table',
    contract={'enforced': true}
  ) 
}}

{#
    Staging model for web events from RetailRocket dataset.
    Standardizes event data with sessionization and UTC timestamps.
#}

WITH source_events AS (
    SELECT 
        timestamp,
        user_id,
        event_type,
        item_id,
        transaction_id,
        event_time,
        event_date,
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM {{ source('bronze', 'events') }}
),

standardized_events AS (
    SELECT 
        -- Surrogate key
        {{ dbt_utils.generate_surrogate_key(['user_id', 'timestamp', 'item_id']) }} AS event_sk,
        
        -- Natural keys
        CAST(user_id AS VARCHAR) AS user_id,
        CAST(item_id AS VARCHAR) AS item_id,
        transaction_id,
        
        -- Timestamps (convert to UTC)
        event_time AS event_time_utc,
        CAST(event_date AS DATE) AS event_date,
        
        -- Event details
        event_type,
        
        -- Generate session ID using window functions
        CONCAT(
            user_id, 
            '_',
            SUM(
                CASE 
                    WHEN event_time - LAG(event_time) OVER (
                        PARTITION BY user_id 
                        ORDER BY event_time
                    ) > INTERVAL '{{ var("session_timeout_minutes") }} minutes' 
                    THEN 1 
                    ELSE 0 
                END
            ) OVER (
                PARTITION BY user_id 
                ORDER BY event_time 
                ROWS UNBOUNDED PRECEDING
            )
        ) AS session_id,
        
        -- Session timing
        FIRST_VALUE(event_time) OVER (
            PARTITION BY user_id,
            CONCAT(
                user_id, 
                '_',
                SUM(
                    CASE 
                        WHEN event_time - LAG(event_time) OVER (
                            PARTITION BY user_id 
                            ORDER BY event_time
                        ) > INTERVAL '{{ var("session_timeout_minutes") }} minutes' 
                        THEN 1 
                        ELSE 0 
                    END
                ) OVER (
                    PARTITION BY user_id 
                    ORDER BY event_time 
                    ROWS UNBOUNDED PRECEDING
                )
            )
            ORDER BY event_time
        ) AS session_start_time,
        
        -- Metadata
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM source_events
),

final AS (
    SELECT 
        event_sk,
        user_id,
        session_id,
        item_id,
        transaction_id,
        event_type,
        event_time_utc,
        event_date,
        session_start_time,
        
        -- Calculate session duration
        EXTRACT(EPOCH FROM (event_time_utc - session_start_time)) / 60.0 AS session_duration_minutes,
        
        -- Add row number within session
        ROW_NUMBER() OVER (
            PARTITION BY session_id 
            ORDER BY event_time_utc
        ) AS event_sequence_in_session,
        
        -- Metadata
        ingest_ts,
        source_file,
        source_name,
        hash_raw
    FROM standardized_events
)

SELECT * FROM final