Table customers {
  customer_id binary(16) [primary key]
  customer_unique_id binary(16) [not null]
  customer_zip_code_prefix integer
  customer_city varchar [not null]
  customer_state varchar(2) [not null]
}

Table geolocation {
  geolocation_zip_code_prefix integer
  geolocation_lat float
  geolocation_lng float
  geolocation_city varchar
  geolocation_state varchar
}

Table order_items {
  order_id binary(16) [primary key]
  order_item_id integer [primary key]
  product_id binary(16) [not null]
  seller_id binary(16) [not null]
  shipping_limit_date datetime [not null]
  price float [not null]
  freight_value float [not null]
}

Table order_payments {
  order_id binary(16) [primary key]
  payment_sequential integer [primary key]
  payment_type varchar [not null]
  payment_installments integer [not null]
  payment_value float [not null]
}

Table order_reviews {
  review_id binary(16) [primary key]
  order_id binary(16) [primary key]
  review_score integer [not null, note: 'must be between 1 and 5 inclusive - not enforced by DBML, see explanation']
  review_comment_title varchar(150)
  review_comment_message varchar(1000)
  review_creation_date date [not null]
  review_answer_timestamp datetime [not null]
}

Table orders {
  order_id binary(16) [primary key]
  customer_id binary(16) [not null]
  /*order_status varchar
  we will use a lookup table instead
  */
  status_id integer [not null]
}

Table product_category_name_translation{
  product_category_name varchar [primary key]
  product_category_name_english varchar [unique, not null]
}

Table products{
  product_id binary(16) [primary key]
  product_category_name varchar 
  product_name_lenght integer
  product_description_lenght integer
  product_photos_qty integer
  product_weight_g float
  product_length_cm float
  product_height_cm float
  product_width_cm float
}

Table sellers {
  seller_id binary(16) [primary key]
  seller_zip_code_prefix integer
  seller_city varchar [not null]
  seller_state varchar(2) [not null]

}

Table order_statuses {
  status_id integer [increment, primary key]
  status_name VARCHAR(20) [unique, not null]
}

Table order_timetable{
  order_id binary(16) [primary key]
  order_purchase_timestamp datetime [not null]
  order_approved_at datetime
  order_delivered_carrier_date datetime
  order_delivered_customer_date datetime
  order_estimated_delivery_date datetime [not null]
}

Table avg_geolocation {
  geolocation_zip_code_prefix integer [primary key]
  geolocation_lat float [not null]
  geolocation_lng float [not null]
  geolocation_city varchar [not null]
  geolocation_state varchar [not null]
}

Ref: "products"."product_category_name" - "product_category_name_translation"."product_category_name"

Ref: "orders"."order_id" < "order_reviews"."order_id"

Ref: "customers"."customer_id" - "orders"."customer_id"

Ref: "orders"."order_id" < "order_payments"."order_id"

Ref: "orders"."order_id" < "order_items"."order_id"

Ref: "products"."product_id" < "order_items"."product_id"

Ref: "sellers"."seller_id" < "order_items"."seller_id"

Ref: "avg_geolocation"."geolocation_zip_code_prefix" < "customers"."customer_zip_code_prefix"

Ref: "avg_geolocation"."geolocation_zip_code_prefix" < "sellers"."seller_zip_code_prefix"

Ref: "order_statuses"."status_id" < "orders"."status_id"