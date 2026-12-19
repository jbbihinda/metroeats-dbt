-- Standardization precedes deduplication; source lacks a line ID.
-- Full-row duplicates are confirmed in M1, Entry 2. Do not dedup order_id + item_id.
WITH deduplicated AS (
    SELECT DISTINCT * FROM {{ ref('stg_orders') }}
), fingerprinted AS (
    SELECT d.*, TO_HEX(SHA256(TO_JSON_STRING(d))) AS order_line_key
    FROM deduplicated AS d
)
SELECT *,
    ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_line_key) AS line_number,
    quantity = 99 AS is_qty_outlier,
    discount_amount IS NULL AS discount_missing
FROM fingerprinted
