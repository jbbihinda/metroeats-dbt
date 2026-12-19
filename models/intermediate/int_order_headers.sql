-- Header fields are functionally dependent on order_id (verified in M1).
-- A separate test detects any future conflicts before ANY_VALUE can hide them.
SELECT order_id,
    ANY_VALUE(order_datetime) AS order_datetime,
    ANY_VALUE(customer_id) AS customer_id,
    ANY_VALUE(restaurant_id) AS restaurant_id,
    ANY_VALUE(driver_id) AS driver_id,
    ANY_VALUE(payment_method) AS payment_method,
    ANY_VALUE(order_status) AS order_status,
    ANY_VALUE(order_tip) AS tip_amount
FROM {{ ref('int_order_lines') }}
GROUP BY order_id
