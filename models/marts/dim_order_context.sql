WITH combinations AS (
    SELECT DISTINCT payment_method, order_status FROM {{ ref('int_order_headers') }}
)
SELECT TO_HEX(SHA256(CONCAT(payment_method, '|', order_status))) AS context_key,
    payment_method, order_status,
    CASE payment_method WHEN 'apple_pay' THEN 'Apple Pay' WHEN 'paypal' THEN 'PayPal' ELSE 'Card' END AS payment_label,
    INITCAP(order_status) AS status_label,
    order_status = 'delivered' AS is_delivered, order_status = 'cancelled' AS is_cancelled
FROM combinations
