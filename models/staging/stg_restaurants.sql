-- Clean, rename and cast only. Preserve NULLs and original grain.
SELECT
    CAST(restaurant_id AS INT64) AS restaurant_id,
    NULLIF(TRIM(CAST(restaurant_name AS STRING)), '') AS restaurant_name,
    LOWER(NULLIF(TRIM(CAST(cuisine AS STRING)), '')) AS cuisine,
    LPAD(NULLIF(TRIM(CAST(zip AS STRING)), ''), 5, '0') AS zip_code,
    NULLIF(TRIM(CAST(city AS STRING)), '') AS city,
    UPPER(NULLIF(TRIM(CAST(state AS STRING)), '')) AS state,
    CAST(commission_rate AS NUMERIC) AS commission_rate,
    CAST(is_active AS INT64) AS is_active
FROM {{ source('metroeats_raw', 'fp_restaurants') }}
