-- All approved deduplicated lines remain available for audit and order counts.
SELECT l.order_line_key, l.order_id, l.line_number, l.order_datetime,
    h.customer_key, h.restaurant_key, h.driver_key, h.date_key, h.context_key,
    m.menu_item_key, l.quantity, l.unit_price, l.recorded_line_total AS recorded_gross_amount,
    l.discount_amount,
    CASE WHEN l.is_qty_outlier THEN CAST(0 AS NUMERIC) ELSE l.recorded_line_total END AS validated_gross_amount,
    CASE WHEN NOT l.is_qty_outlier AND h.order_status = 'delivered'
         THEN l.recorded_line_total ELSE CAST(0 AS NUMERIC) END AS delivered_gross_amount,
    CASE WHEN NOT l.is_qty_outlier AND h.order_status = 'delivered'
         THEN l.recorded_line_total - COALESCE(l.discount_amount, 0) ELSE CAST(0 AS NUMERIC) END AS delivered_net_amount_est,
    1 AS line_count, l.is_qty_outlier, l.discount_missing,
    l.restaurant_id != m.catalog_restaurant_id AS menu_restaurant_mismatch
FROM {{ ref('int_order_lines') }} AS l
LEFT JOIN {{ ref('int_order_keys') }} AS h USING (order_id)
LEFT JOIN {{ ref('dim_menu_item') }} AS m ON l.item_id = m.item_id
