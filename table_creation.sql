-- Generated from schema.sql
-- Assumptions made where schema.sql left a column ambiguous are called out
-- in chat after this file, not inline as comments.

CREATE DATABASE IF NOT EXISTS oltp
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE oltp;

-- ---------------------------------------------------------------------
-- Tables with no foreign key dependencies
-- ---------------------------------------------------------------------

CREATE TABLE avg_geolocation (
  geolocation_zip_code_prefix INT NOT NULL,
  geolocation_lat FLOAT NOT NULL,
  geolocation_lng FLOAT NOT NULL,
  geolocation_city VARCHAR(100) NOT NULL,
  geolocation_state VARCHAR(2) NOT NULL,
  PRIMARY KEY (geolocation_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE order_statuses (
  status_id INT NOT NULL AUTO_INCREMENT,
  status_name VARCHAR(20) NOT NULL,
  PRIMARY KEY (status_id),
  UNIQUE KEY uq_order_statuses_status_name (status_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE product_category_name_translation (
  product_category_name VARCHAR(50) NOT NULL,
  product_category_name_english VARCHAR(50) NOT NULL,
  PRIMARY KEY (product_category_name),
  UNIQUE KEY uq_pcnt_english (product_category_name_english)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Raw geolocation table, kept as-is (not deduplicated, not FK'd to anything)
-- No primary key: the raw data has duplicate (zip, lat, lng) rows and this
-- table is just a reference copy, not joined against by anything.
CREATE TABLE geolocation (
  geolocation_zip_code_prefix INT NOT NULL,
  geolocation_lat FLOAT NOT NULL,
  geolocation_lng FLOAT NOT NULL,
  geolocation_city VARCHAR(100),
  geolocation_state VARCHAR(2),
  INDEX idx_geolocation_zip (geolocation_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Tables depending on avg_geolocation
-- ---------------------------------------------------------------------

CREATE TABLE customers (
  customer_id BINARY(16) NOT NULL,
  customer_unique_id BINARY(16) NOT NULL,
  customer_zip_code_prefix INT,
  customer_city VARCHAR(100) NOT NULL,
  customer_state VARCHAR(2) NOT NULL,
  PRIMARY KEY (customer_id),
  CONSTRAINT fk_customers_zip
    FOREIGN KEY (customer_zip_code_prefix)
    REFERENCES avg_geolocation (geolocation_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE sellers (
  seller_id BINARY(16) NOT NULL,
  seller_zip_code_prefix INT,
  seller_city VARCHAR(100) NOT NULL,
  seller_state VARCHAR(2) NOT NULL,
  PRIMARY KEY (seller_id),
  CONSTRAINT fk_sellers_zip
    FOREIGN KEY (seller_zip_code_prefix)
    REFERENCES avg_geolocation (geolocation_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Products (depends on product_category_name_translation)
-- ---------------------------------------------------------------------

CREATE TABLE products (
  product_id BINARY(16) NOT NULL,
  product_category_name VARCHAR(50),
  product_name_lenght INT,
  product_description_lenght INT,
  product_photos_qty INT,
  product_weight_g FLOAT,
  product_length_cm FLOAT,
  product_height_cm FLOAT,
  product_width_cm FLOAT,
  PRIMARY KEY (product_id),
  CONSTRAINT fk_products_category
    FOREIGN KEY (product_category_name)
    REFERENCES product_category_name_translation (product_category_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Orders (depends on customers, order_statuses)
-- ---------------------------------------------------------------------

CREATE TABLE orders (
  order_id BINARY(16) NOT NULL,
  customer_id BINARY(16) NOT NULL,
  status_id INT NOT NULL,
  PRIMARY KEY (order_id),
  CONSTRAINT fk_orders_customer
    FOREIGN KEY (customer_id)
    REFERENCES customers (customer_id),
  CONSTRAINT fk_orders_status
    FOREIGN KEY (status_id)
    REFERENCES order_statuses (status_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Tables depending on orders (and, for order_items, products/sellers)
-- ---------------------------------------------------------------------

CREATE TABLE order_items (
  order_id BINARY(16) NOT NULL,
  order_item_id INT NOT NULL,
  product_id BINARY(16) NOT NULL,
  seller_id BINARY(16) NOT NULL,
  shipping_limit_date DATETIME NOT NULL,
  price FLOAT NOT NULL,
  freight_value FLOAT NOT NULL,
  PRIMARY KEY (order_id, order_item_id),
  CONSTRAINT fk_order_items_order
    FOREIGN KEY (order_id)
    REFERENCES orders (order_id),
  CONSTRAINT fk_order_items_product
    FOREIGN KEY (product_id)
    REFERENCES products (product_id),
  CONSTRAINT fk_order_items_seller
    FOREIGN KEY (seller_id)
    REFERENCES sellers (seller_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE order_payments (
  order_id BINARY(16) NOT NULL,
  payment_sequential INT NOT NULL,
  payment_type VARCHAR(20) NOT NULL,
  payment_installments INT NOT NULL,
  payment_value FLOAT NOT NULL,
  PRIMARY KEY (order_id, payment_sequential),
  CONSTRAINT fk_order_payments_order
    FOREIGN KEY (order_id)
    REFERENCES orders (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE order_reviews (
  review_id BINARY(16) NOT NULL,
  order_id BINARY(16) NOT NULL,
  review_score INT NOT NULL,
  review_comment_title VARCHAR(150),
  review_comment_message VARCHAR(1000),
  review_creation_date DATE NOT NULL,
  review_answer_timestamp DATETIME NOT NULL,
  PRIMARY KEY (review_id, order_id),
  CONSTRAINT fk_order_reviews_order
    FOREIGN KEY (order_id)
    REFERENCES orders (order_id),
  CONSTRAINT chk_order_reviews_score
    CHECK (review_score BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE order_timetable (
  order_id BINARY(16) NOT NULL,
  order_purchase_timestamp DATETIME NOT NULL,
  order_approved_at DATETIME,
  order_delivered_carrier_date DATETIME,
  order_delivered_customer_date DATETIME,
  order_estimated_delivery_date DATETIME NOT NULL,
  PRIMARY KEY (order_id),
  CONSTRAINT fk_order_timetable_order
    FOREIGN KEY (order_id)
    REFERENCES orders (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
