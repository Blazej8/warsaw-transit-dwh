WITH raw_data AS (
    SELECT * FROM {{ source('raw_wtp', 'staging_raw_positions') }}
),

deduplicated AS (
    SELECT
        COALESCE(
    NULLIF(line_number, 'UNKNOWN'),
    NULLIF(SPLIT_PART(brigade, '/', 2), ''),
    'UNKNOWN'
) AS line_number,
        vehicle_number,
        brigade,
        vehicle_type,
        latitude,
        longitude,
        gps_timestamp,
        ingested_at,
        ROW_NUMBER() OVER (
            PARTITION BY vehicle_number, gps_timestamp
            ORDER BY ingested_at DESC
        ) AS rn
    FROM raw_data
    WHERE latitude BETWEEN 52.0 AND 52.4
      AND longitude BETWEEN 20.8 AND 21.3
)

SELECT
    line_number,
    vehicle_number,
    brigade,
    vehicle_type,
    latitude,
    longitude,
    gps_timestamp,
    ingested_at
FROM deduplicated
WHERE rn = 1