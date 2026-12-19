-- Clean, rename and cast only. Preserve NULLs and original grain.
SELECT
    CAST(item_id AS INT64) AS item_id,
    CAST(restaurant_id AS INT64) AS catalog_restaurant_id,
    NULLIF(TRIM(CAST(item_name AS STRING)), '') AS item_name,
    LOWER(NULLIF(TRIM(CAST(item_category AS STRING)), '')) AS item_category,
    CAST(base_price AS NUMERIC) AS base_price
FROM {{ source('metroeats_raw', 'fp_menu_items') }}
