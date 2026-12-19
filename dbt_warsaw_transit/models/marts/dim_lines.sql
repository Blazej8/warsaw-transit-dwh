{{ config(materialized='table') }}

SELECT DISTINCT
    MD5(line_number || '_' || vehicle_type) AS line_id,
    line_number,
    vehicle_type
FROM {{ ref('stg_positions') }}
WHERE line_number IS NOT NULL