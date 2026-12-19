-- Order-level fact; never join to line fact before aggregating independently.
SELECT TO_HEX(SHA256(CAST(order_id AS STRING))) AS order_key, order_id, order_datetime,
    customer_key, restaurant_key, driver_key, date_key, context_key, tip_amount,
    1 AS order_count, IF(order_status = 'cancelled', 1, 0) AS cancelled_order_count,
    IF(tip_amount IS NULL, 0, 1) AS tip_recorded_count
FROM {{ ref('int_order_keys') }}
