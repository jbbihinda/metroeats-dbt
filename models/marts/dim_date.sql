WITH bounds AS (
    SELECT MIN(DATE(order_datetime)) AS first_date, MAX(DATE(order_datetime)) AS last_date
    FROM {{ ref('int_order_headers') }}
), calendar AS (
    SELECT full_date, first_date, last_date FROM bounds,
    UNNEST(GENERATE_DATE_ARRAY(first_date, last_date)) AS full_date
)
SELECT CAST(FORMAT_DATE('%Y%m%d', full_date) AS INT64) AS date_key,
    full_date, EXTRACT(YEAR FROM full_date) AS calendar_year,
    EXTRACT(QUARTER FROM full_date) AS calendar_quarter,
    EXTRACT(MONTH FROM full_date) AS month_number, DATE_TRUNC(full_date, MONTH) AS month_start,
    EXTRACT(DAY FROM full_date) AS day_of_month, EXTRACT(DAYOFWEEK FROM full_date) AS day_of_week,
    (DATE_TRUNC(full_date, MONTH) < first_date OR LAST_DAY(full_date, MONTH) > last_date) AS is_partial_month
FROM calendar
