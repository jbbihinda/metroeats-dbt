-- Cancelled or anomalous gross must not flow into delivered sales; only the estimated net measure substitutes zero for an unknown discount.
SELECT f.order_line_key FROM {{ ref('fct_order_lines') }} AS f
JOIN {{ ref('dim_order_context') }} AS c USING (context_key)
WHERE f.delivered_gross_amount != IF(c.is_delivered AND NOT f.is_qty_outlier, f.recorded_gross_amount, 0)
   OR f.delivered_net_amount_est != IF(c.is_delivered AND NOT f.is_qty_outlier, f.recorded_gross_amount - COALESCE(f.discount_amount, 0), 0)
