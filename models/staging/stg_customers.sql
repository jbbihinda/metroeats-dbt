-- Clean, rename and cast only. Preserve NULLs and original grain.
SELECT
    CAST(customer_id AS INT64) AS customer_id,
    NULLIF(TRIM(CAST(first_name AS STRING)), '') AS first_name,
    NULLIF(TRIM(CAST(last_name AS STRING)), '') AS last_name,
    LOWER(NULLIF(TRIM(CAST(email AS STRING)), '')) AS email,
    NULLIF(TRIM(CAST(phone AS STRING)), '') AS phone,
    LPAD(NULLIF(TRIM(CAST(zip AS STRING)), ''), 5, '0') AS zip_code,
    NULLIF(TRIM(CAST(city AS STRING)), '') AS city,
    UPPER(NULLIF(TRIM(CAST(state AS STRING)), '')) AS state,
    LOWER(NULLIF(TRIM(CAST(loyalty_tier AS STRING)), '')) AS loyalty_tier,
    CAST(signup_date AS DATE) AS signup_date
FROM {{ source('metroeats_raw', 'fp_customers') }}
