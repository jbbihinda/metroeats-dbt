-- A mismatch changes money or hides quantity 99 and missing discounts.
SELECT order_line_key FROM {{ ref('fct_order_lines') }}
WHERE quantity <= 0 OR unit_price <= 0
    OR ABS(recorded_gross_amount - quantity * unit_price) > 0.005
    OR (discount_amount IS NOT NULL AND (discount_amount < 0 OR discount_amount > recorded_gross_amount))
    OR is_qty_outlier != (quantity = 99)
    OR validated_gross_amount != IF(is_qty_outlier, 0, recorded_gross_amount)
    OR discount_missing != (discount_amount IS NULL)
