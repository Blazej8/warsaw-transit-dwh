{{ config(materialized='table') }}

SELECT DISTINCT ON (vehicle_number)
    MD5(vehicle_number) AS vehicle_id,
    vehicle_number,
    brigade
FROM {{ ref('stg_positions') }}
WHERE vehicle_number IS NOT NULL
ORDER BY vehicle_number, gps_timestamp DESC