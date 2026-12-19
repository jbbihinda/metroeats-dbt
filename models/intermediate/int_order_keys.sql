-- Resolve each order to a single dimension version; left joins expose missing keys.
-- DATETIME has no source timezone. UTC is a technical comparison convention only.
SELECT h.*, c.customer_key, r.restaurant_key, d.driver_key, dt.date_key, ctx.context_key
FROM {{ ref('int_order_headers') }} AS h
LEFT JOIN {{ ref('dim_customer') }} AS c
    ON h.customer_id = c.customer_id
    AND TIMESTAMP(h.order_datetime, 'UTC') >= c.effective_at
    AND TIMESTAMP(h.order_datetime, 'UTC') < c.expiration_at
LEFT JOIN {{ ref('dim_restaurant') }} AS r
    ON h.restaurant_id = r.restaurant_id
    AND TIMESTAMP(h.order_datetime, 'UTC') >= r.effective_at
    AND TIMESTAMP(h.order_datetime, 'UTC') < r.expiration_at
LEFT JOIN {{ ref('dim_driver') }} AS d ON h.driver_id = d.driver_id
LEFT JOIN {{ ref('dim_date') }} AS dt ON DATE(h.order_datetime) = dt.full_date
LEFT JOIN {{ ref('dim_order_context') }} AS ctx
    ON h.payment_method = ctx.payment_method AND h.order_status = ctx.order_status
