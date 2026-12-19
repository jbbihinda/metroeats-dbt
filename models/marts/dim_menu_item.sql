SELECT TO_HEX(SHA256(CAST(item_id AS STRING))) AS menu_item_key,
    item_id, item_name, item_category, base_price,
    CASE WHEN base_price < 10 THEN 'under 10' WHEN base_price < 20 THEN '10 to under 20' ELSE '20+' END AS price_band,
    catalog_restaurant_id
FROM {{ ref('stg_menu_items') }}
