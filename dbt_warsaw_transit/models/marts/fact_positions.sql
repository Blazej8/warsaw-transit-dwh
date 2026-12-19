{{ config(materialized='table') }}

WITH ordered_positions AS (
    SELECT
        line_number,
        vehicle_type,
        vehicle_number,
        latitude,
        longitude,
        gps_timestamp,
        LAG(latitude) OVER (PARTITION BY vehicle_number ORDER BY gps_timestamp) AS prev_lat,
        LAG(longitude) OVER (PARTITION BY vehicle_number ORDER BY gps_timestamp) AS prev_lon,
        LAG(gps_timestamp) OVER (PARTITION BY vehicle_number ORDER BY gps_timestamp) AS prev_time
    FROM {{ ref('stg_positions') }}
),

with_speed AS (
    SELECT
        MD5(line_number || '_' || vehicle_type) AS line_id,
        MD5(vehicle_number) AS vehicle_id,
        latitude,
        longitude,
        gps_timestamp,
        CASE
            WHEN prev_lat IS NULL OR prev_time IS NULL OR gps_timestamp <= prev_time THEN NULL
            ELSE ROUND(
                (
                    6371 * 2 * ASIN(
                        SQRT(
                            POWER(SIN(RADIANS(latitude - prev_lat) / 2), 2) +
                            COS(RADIANS(prev_lat)) * COS(RADIANS(latitude)) *
                            POWER(SIN(RADIANS(longitude - prev_lon) / 2), 2)
                        )
                    ) / (EXTRACT(EPOCH FROM (gps_timestamp - prev_time)) / 3600.0)
                )::NUMERIC,
                2
            )
        END AS speed_kmh
    FROM ordered_positions
)

SELECT
    line_id,
    vehicle_id,
    latitude,
    longitude,
    CASE
        WHEN speed_kmh BETWEEN 0 AND 120 THEN speed_kmh
        ELSE NULL
    END AS speed_kmh,
    gps_timestamp
FROM with_speed