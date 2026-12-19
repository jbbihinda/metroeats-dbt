-- A fan-out or dropped line would alter row count and gross money relative to the canonical line set.
WITH expected AS (SELECT COUNT(*) AS n, SUM(recorded_line_total) AS gross FROM {{ ref('int_order_lines') }}),
actual AS (SELECT COUNT(*) AS n, SUM(recorded_gross_amount) AS gross FROM {{ ref('fct_order_lines') }})
SELECT expected.n AS expected_n, actual.n AS actual_n, expected.gross AS expected_gross, actual.gross AS actual_gross FROM expected CROSS JOIN actual
WHERE expected.n != actual.n OR expected.gross != actual.gross
