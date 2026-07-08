# Entity List with Justification

Source dataset: Olist Brazilian e-commerce public dataset (9 raw Excel extracts).
Final schema: 12 entities (see `schema.sql` / `table_creation.sql`).

## Core business entities

### 1. `customers`
Holds one row per customer account (`customer_id`) plus a stable `customer_unique_id`
that identifies the same real-world person across repeat orders. Kept separate from
`orders` because a customer's identity/location attributes don't change per order and
would otherwise be repeated on every order row.

### 2. `sellers`
One row per seller/merchant. Separated from `order_items` for the same reason as
customers — seller city/state/zip are seller attributes, not order-item attributes,
and would be massively duplicated if inlined.

### 3. `products`
One row per product (`product_id`) with physical attributes (weight, dimensions,
photo count, name/description length). Separated from `order_items` because a product
can appear in many order items; storing product attributes on every line item would
duplicate data and risk inconsistency if attributes were ever corrected.

### 4. `product_category_name_translation`
Lookup table mapping the raw (Portuguese) category name used in `products` to its
English translation. Extracted as its own entity because it's a pure dictionary/lookup
— a small, static set of (name → translation) pairs reused by many products — the
textbook case for a separate lookup table instead of repeating the translation on
every product row.

### 5. `orders`
One row per order: which customer placed it and its current status. Deliberately kept
narrow — timestamps and the original free-text status were split out into their own
entities (see below) so `orders` represents just the order identity/relationship,
not its full lifecycle history.

## Derived / normalized lookup entities

### 6. `order_statuses`
Extracted from the distinct values of `orders.order_status` (a free-text column in
the raw data: `delivered`, `shipped`, `canceled`, etc.). Justification: the raw
column was a low-cardinality repeated string; normalizing it into an ID + name lookup
avoids storing/repeating the string on every order and gives a natural place to
enforce the valid set of statuses via a foreign key.

### 7. `order_timetable`
Split out of `orders` because the timestamp columns (purchase, approved, delivered-to-
carrier, delivered-to-customer, estimated delivery) are a distinct concern from order
identity — they're a timeline/audit trail of one order's lifecycle, several of them
nullable (not every order reaches every stage), and grouping them separately keeps
`orders` itself narrow and makes the "what happened when" concern independently
queryable.

## Order line-item / transaction entities

### 8. `order_items`
One row per (order, item) pair — an order can contain multiple products from
multiple sellers, each with its own price, freight, and shipping deadline. This is
an inherent many-to-many resolution: an order has many items, a product/seller
appears in many items, so it must be its own entity with a composite key
(`order_id`, `order_item_id`).

### 9. `order_payments`
One row per (order, payment attempt) pair. Justified as its own entity because a
single order can be paid via multiple installments/payment methods
(`payment_sequential`), which is a one-to-many relationship from `orders` that
can't be flattened into the `orders` row itself.

### 10. `order_reviews`
One row per (review, order) pair — customer feedback tied to an order (score,
optional comment title/message, timestamps). Kept separate from `orders` because
it's an optional, independently-timed event (a review may arrive long after the
order, or never), not an inherent order attribute.

## Geolocation entities

### 11. `geolocation`
The raw zip/lat/lng/city/state reference data, kept unmodified (no primary key,
duplicates included) as a source-of-truth archival copy. Justified as separate from
`avg_geolocation` because the raw file contains ~39% exact duplicate rows and
multiple lat/lng readings per zip prefix — it's not usable directly as a dimension
table, but is retained in case raw-level detail is ever needed.

### 12. `avg_geolocation`
Derived from `geolocation`: one row per `geolocation_zip_code_prefix`, with
lat/lng averaged and city/state resolved by mode. Justified as its own entity
because it's the entity that actually needs a clean, unique key
(`geolocation_zip_code_prefix`) to serve as the FK target for
`customers.customer_zip_code_prefix` and `sellers.seller_zip_code_prefix` — something
the raw `geolocation` table structurally cannot do.
