# Design Decisions

## Normalization decisions

**Extracted `order_statuses` as a lookup table instead of a free-text column.**
The raw `orders.order_status` is a low-cardinality repeated string. Normalizing it
to an `INT` foreign key against a small lookup table removes redundant string
storage and lets the valid set of statuses be enforced by a foreign key rather than
by convention.

**Split `order_timetable` out of `orders`.**
The five timestamp columns describe an order's lifecycle, not its identity, and
several are nullable (not every order reaches every stage). Separating them keeps
`orders` narrow and isolates the "nullable timeline" concern from the core
order/customer/status relationship.

**Derived `avg_geolocation` from raw `geolocation`, kept both tables.**
The raw geolocation extract has ~39% exact duplicate rows and multiple lat/lng
readings per zip prefix, so it cannot serve as a clean dimension table on its own.
Rather than deduplicating destructively, the raw table was kept as-is (no primary
key, just an index) as a source-of-truth archive, and a derived `avg_geolocation`
table (avg lat/lng, mode city/state per zip prefix) was built specifically to serve
as the FK target for customer/seller zip codes.

## Physical/type decisions

**All ID/UUID columns stored as `BINARY(16)` instead of `CHAR(32)` hex strings.**
The raw data encodes IDs as 32-character hex strings. These were decoded to raw
16-byte binary (`pl.col(col).str.decode("hex")` in Polars) before load, since
`BINARY(16)` roughly halves storage per ID and produces smaller, faster indexes
than comparing 32-character strings — with no loss of information, since the
conversion is reversible.

**`VARCHAR` lengths verified against actual data, not guessed.**
Rather than picking round numbers, a length-checking script (`pl.col(col).str.len_chars().max()`)
was run against every text column across all raw files before finalizing
`table_creation.sql`. All assumed lengths (e.g., `city VARCHAR(100)`,
`state VARCHAR(2)`, `review_comment_message VARCHAR(1000)`) checked out against the
real data's maximum observed length.

**`FLOAT` used for price/freight/payment/lat-lng columns.**
Matches the DBML schema's original typing; no fixed-point/`DECIMAL` requirement was
raised for this dataset, so `FLOAT` was carried through to the DDL as-is.

**Charset/collation: `utf8mb4` / `utf8mb4_unicode_ci`, engine `InnoDB`.**
`utf8mb4` needed for correct handling of the Portuguese text in city/category
names (accents, special characters); `InnoDB` required for foreign key and CHECK
constraint support.

## Constraint decisions

**`customer_zip_code_prefix` and `seller_zip_code_prefix` made nullable.**
Originally `NOT NULL`, but some customer/seller zip prefixes in the raw data don't
exist anywhere in the geolocation dataset. Rather than dropping those rows or
inventing placeholder geolocation rows, the FK columns were made nullable and a
Polars `is_in()` check nulls out any zip prefix at load time that has no match in
`avg_geolocation` — preserving the customer/seller row while leaving the
unresolvable FK unset.

**`products.product_category_name` made nullable for the same reason** — some
product categories in the raw data have no corresponding row in
`product_category_name_translation`; those are nulled out via the same `is_in()`
pattern before load rather than being dropped or invented.

**`review_score` constrained to 1–5 via a real `CHECK` constraint in
`table_creation.sql`, documented only as a `note:` in `schema.sql`.**
DBML (the modeling language used for `schema.sql`) has no native CHECK-constraint
syntax, so the business rule was documented as a note there. Since the target is
MySQL 8.0.41 (CHECK constraints supported since 8.0.16), the actual DDL
(`table_creation.sql`) implements it as an enforced
`CHECK (review_score BETWEEN 1 AND 5)`.

**No primary key on the raw `geolocation` table.**
The original design had a 3-column composite PK (zip, lat, lng), but ~39% of rows
are exact duplicates, which a real PK can't tolerate. Rather than deduplicating the
archival copy, the PK was dropped entirely and replaced with a plain (non-unique)
index on `geolocation_zip_code_prefix` for lookup performance — `avg_geolocation`
is the table that actually carries a primary key and serves as the FK target.

**Composite primary keys reflect natural keys in the source data:**
`order_items (order_id, order_item_id)`, `order_payments (order_id,
payment_sequential)`, `order_reviews (review_id, order_id)`. These mirror how the
raw dataset already disambiguates repeated rows for the same order (multiple
items, multiple payment installments, multiple reviews), rather than introducing
surrogate keys where the data already provides a natural composite one.

## Tooling decisions

**`pymysql` over SQLAlchemy for the connection check and load scripts.**
SQLAlchemy's ORM/engine layer was unnecessary for this project's simple
connect-and-`executemany` workflow; direct `pymysql` was chosen for a thinner,
more transparent dependency.

**Data transformed with Polars, exported to Parquet (`data_cleaned/`), then loaded
into MySQL via `pymysql` in FK-safe dependency order.**
Parquet was used as the intermediate format between the transform notebook and the
load script so that transformation (in Polars) and loading (via pymysql) are
decoupled, reproducible steps rather than one monolithic script.
