-- Order totals, cancellation rates and recorded-tip coverage must use one row per order.
SELECT f.order_id FROM {{ ref('fct_orders') }} AS f
JOIN {{ ref('dim_order_context') }} AS c USING (context_key)
WHERE f.order_count != 1 OR f.cancelled_order_count != IF(c.is_cancelled, 1, 0)
   OR f.tip_recorded_count != IF(f.tip_amount IS NULL, 0, 1)
