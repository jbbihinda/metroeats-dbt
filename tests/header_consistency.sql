-- Conflicting header values would make ANY_VALUE arbitrary and could attach a tip to the wrong driver or customer.
SELECT order_id FROM {{ ref('int_order_lines') }}
GROUP BY order_id
HAVING COUNT(DISTINCT TO_JSON_STRING(STRUCT(order_datetime, customer_id, restaurant_id, driver_id,
    payment_method, order_status, order_tip))) != 1
