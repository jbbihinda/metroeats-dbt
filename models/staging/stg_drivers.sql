-- Clean, rename and cast only. Preserve NULLs and original grain.
SELECT
    CAST(driver_id AS INT64) AS driver_id,
    NULLIF(TRIM(CAST(driver_name AS STRING)), '') AS driver_name,
    LOWER(NULLIF(TRIM(CAST(vehicle_type AS STRING)), '')) AS vehicle_type,
    LOWER(NULLIF(TRIM(CAST(region AS STRING)), '')) AS region,
    CAST(hire_date AS DATE) AS hire_date,
    LOWER(NULLIF(TRIM(CAST(status AS STRING)), '')) AS driver_status
FROM {{ source('metroeats_raw', 'fp_drivers') }}
