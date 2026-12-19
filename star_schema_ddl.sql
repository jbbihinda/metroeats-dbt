-- BigQuery GoogleSQL: logical warehouse DDL; do NOT execute before dbt setup.
-- Run separately only in an empty dataset of the same location as the raw sources.
-- dbt creates mart tables itself; BigQuery PK/FK metadata is NOT ENFORCED.
-- NOT NULL here expresses proposed DDL; dbt test enforces required values in generated marts.

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.dim_customer` (
    customer_key STRING NOT NULL,
    customer_id INT64 NOT NULL,
    first_name STRING NOT NULL,
    last_name STRING NOT NULL,
    city STRING NOT NULL,
    state STRING NOT NULL,
    zip_code STRING NOT NULL,
    signup_date DATE NOT NULL,
    loyalty_tier STRING NOT NULL,
    current_loyalty_tier STRING NOT NULL,
    effective_at TIMESTAMP NOT NULL,
    expiration_at TIMESTAMP NOT NULL,
    is_current BOOL NOT NULL,
    history_known BOOL NOT NULL,
    PRIMARY KEY (customer_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.dim_restaurant` (
    restaurant_key STRING NOT NULL,
    restaurant_id INT64 NOT NULL,
    restaurant_name STRING NOT NULL,
    brand STRING NOT NULL,
    cuisine STRING NOT NULL,
    city STRING NOT NULL,
    state STRING NOT NULL,
    zip_code STRING NOT NULL,
    commission_rate NUMERIC,
    is_active BOOL,
    current_commission_rate NUMERIC NOT NULL,
    current_is_active BOOL NOT NULL,
    effective_at TIMESTAMP NOT NULL,
    expiration_at TIMESTAMP NOT NULL,
    is_current BOOL NOT NULL,
    history_known BOOL NOT NULL,
    PRIMARY KEY (restaurant_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.dim_menu_item` (
    menu_item_key STRING NOT NULL,
    item_id INT64 NOT NULL,
    item_name STRING NOT NULL,
    item_category STRING NOT NULL,
    base_price NUMERIC NOT NULL,
    price_band STRING NOT NULL,
    catalog_restaurant_id INT64 NOT NULL,
    PRIMARY KEY (menu_item_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.dim_driver` (
    driver_key STRING NOT NULL,
    driver_id INT64 NOT NULL,
    driver_name STRING NOT NULL,
    vehicle_type STRING NOT NULL,
    region STRING NOT NULL,
    hire_date DATE NOT NULL,
    driver_status STRING NOT NULL,
    PRIMARY KEY (driver_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.dim_date` (
    date_key INT64 NOT NULL,
    full_date DATE NOT NULL,
    calendar_year INT64 NOT NULL,
    calendar_quarter INT64 NOT NULL,
    month_number INT64 NOT NULL,
    month_start DATE NOT NULL,
    day_of_month INT64 NOT NULL,
    day_of_week INT64 NOT NULL,
    is_partial_month BOOL NOT NULL,
    PRIMARY KEY (date_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.dim_order_context` (
    context_key STRING NOT NULL,
    payment_method STRING NOT NULL,
    order_status STRING NOT NULL,
    payment_label STRING NOT NULL,
    status_label STRING NOT NULL,
    is_delivered BOOL NOT NULL,
    is_cancelled BOOL NOT NULL,
    PRIMARY KEY (context_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.fct_order_lines` (
    order_line_key STRING NOT NULL,
    order_id INT64 NOT NULL,
    line_number INT64 NOT NULL,
    order_datetime DATETIME NOT NULL,
    customer_key STRING NOT NULL,
    restaurant_key STRING NOT NULL,
    driver_key STRING NOT NULL,
    date_key INT64 NOT NULL,
    context_key STRING NOT NULL,
    menu_item_key STRING NOT NULL,
    quantity INT64 NOT NULL,
    unit_price NUMERIC NOT NULL,
    recorded_gross_amount NUMERIC NOT NULL,
    discount_amount NUMERIC,
    validated_gross_amount NUMERIC NOT NULL,
    delivered_gross_amount NUMERIC NOT NULL,
    delivered_net_amount_est NUMERIC NOT NULL,
    line_count INT64 NOT NULL,
    is_qty_outlier BOOL NOT NULL,
    discount_missing BOOL NOT NULL,
    menu_restaurant_mismatch BOOL NOT NULL,
    PRIMARY KEY (order_line_key) NOT ENFORCED,
    FOREIGN KEY (customer_key) REFERENCES `aly6600-510203.Milestone3.dim_customer`(customer_key) NOT ENFORCED,
    FOREIGN KEY (restaurant_key) REFERENCES `aly6600-510203.Milestone3.dim_restaurant`(restaurant_key) NOT ENFORCED,
    FOREIGN KEY (driver_key) REFERENCES `aly6600-510203.Milestone3.dim_driver`(driver_key) NOT ENFORCED,
    FOREIGN KEY (date_key) REFERENCES `aly6600-510203.Milestone3.dim_date`(date_key) NOT ENFORCED,
    FOREIGN KEY (context_key) REFERENCES `aly6600-510203.Milestone3.dim_order_context`(context_key) NOT ENFORCED,
    FOREIGN KEY (menu_item_key) REFERENCES `aly6600-510203.Milestone3.dim_menu_item`(menu_item_key) NOT ENFORCED
);

CREATE TABLE IF NOT EXISTS `aly6600-510203.Milestone3.fct_orders` (
    order_key STRING NOT NULL,
    order_id INT64 NOT NULL,
    order_datetime DATETIME NOT NULL,
    customer_key STRING NOT NULL,
    restaurant_key STRING NOT NULL,
    driver_key STRING NOT NULL,
    date_key INT64 NOT NULL,
    context_key STRING NOT NULL,
    tip_amount NUMERIC,
    order_count INT64 NOT NULL,
    cancelled_order_count INT64 NOT NULL,
    tip_recorded_count INT64 NOT NULL,
    PRIMARY KEY (order_key) NOT ENFORCED,
    FOREIGN KEY (customer_key) REFERENCES `aly6600-510203.Milestone3.dim_customer`(customer_key) NOT ENFORCED,
    FOREIGN KEY (restaurant_key) REFERENCES `aly6600-510203.Milestone3.dim_restaurant`(restaurant_key) NOT ENFORCED,
    FOREIGN KEY (driver_key) REFERENCES `aly6600-510203.Milestone3.dim_driver`(driver_key) NOT ENFORCED,
    FOREIGN KEY (date_key) REFERENCES `aly6600-510203.Milestone3.dim_date`(date_key) NOT ENFORCED,
    FOREIGN KEY (context_key) REFERENCES `aly6600-510203.Milestone3.dim_order_context`(context_key) NOT ENFORCED
);
