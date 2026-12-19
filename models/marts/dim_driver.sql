SELECT TO_HEX(SHA256(CAST(driver_id AS STRING))) AS driver_key,
    driver_id, driver_name, vehicle_type, region, hire_date, driver_status
FROM {{ ref('stg_drivers') }}
