# OLTP — Olist E-commerce MySQL Database

Building a normalized OLTP MySQL database from the Olist Brazilian e-commerce
public dataset (raw Excel extracts).

## Pipeline

1. **`exploration.ipynb`** — initial profiling of the raw Excel files
   (`data_profiling` reports).
2. **`transform.ipynb`** — the main working notebook. Reads all 9 raw Excel
   files from `data/`, performs all Polars transformations (lookup table
   extraction, dtype casts, binary-encoding IDs, FK-orphan nulling), and
   exports final tables as Parquet to `data_cleaned/`. Also contains the
   MySQL connection check and the load-to-MySQL cell (pymysql,
   `executemany`, tables inserted in FK-safe dependency order).
3. **`schema.sql`** — DBML schema (source of truth for the logical design,
   viewable on dbdiagram.io). DBML has no CHECK-constraint syntax, so
   business rules like `review_score BETWEEN 1 AND 5` are documented via
   `note:` fields, not enforced here.
4. **`table_creation.sql`** — real MySQL 8.0.41 DDL generated from
   `schema.sql`, in FK-safe dependency order, with named constraints, real
   `CHECK` constraints, and indexes. Run this against MySQL before loading
   data.
5. **`data_cleaned/*.parquet`** — final transformed tables, named to match
   `schema.sql`/`table_creation.sql` table names. Loaded into MySQL via the
   load cell in `transform.ipynb`.
6. **`entity_list.md`** / **`design_decisions.md`** — project deliverables
   documenting the entities and the reasoning behind schema/design choices.

## Database

- MySQL Server 8.0.41 (local Windows service, `MySQL80`), database `oltp`.
- Engine `InnoDB`, charset `utf8mb4`, collation `utf8mb4_unicode_ci`.
- 12 tables: `customers`, `sellers`, `products`,
  `product_category_name_translation`, `orders`, `order_statuses`,
  `order_timetable`, `order_items`, `order_payments`, `order_reviews`,
  `geolocation`, `avg_geolocation`. See `entity_list.md` for what each is
  and why it exists.

## Conventions / decisions to respect

- **pymysql only — never SQLAlchemy.** All DB connection/load code in this
  project uses pymysql directly.
- **Polars, not pandas**, for all dataframe work.
- All ID/UUID columns (`*_id`) are `BINARY(16)` in MySQL, decoded from the
  raw hex-string Excel data via `.str.decode("hex")`. When querying them
  directly in a MySQL client, wrap in `HEX(...)` to get readable output.
- `customer_zip_code_prefix`, `seller_zip_code_prefix`, and
  `products.product_category_name` are **nullable FKs** — some raw zip
  prefixes/categories have no match in `avg_geolocation` /
  `product_category_name_translation`, and are nulled out at transform
  time (via `is_in()` checks) rather than dropped.
- `geolocation` is the raw, undeduplicated reference table — **no primary
  key** (raw data has ~39% exact duplicate rows), just an index. It is not
  joined against; **`avg_geolocation`** (avg lat/lng, mode city/state per
  zip prefix, PK on `geolocation_zip_code_prefix`) is the actual FK target
  for customer/seller zip codes.
- VARCHAR lengths in `table_creation.sql` were verified against actual max
  string lengths in the raw data, not guessed — see `design_decisions.md`
  for the specific lengths chosen.
- Load order into MySQL must respect FK dependencies: tables with no FK
  dependencies first (`avg_geolocation`, `order_statuses`,
  `product_category_name_translation`, `geolocation`), then `customers`/
  `sellers`, then `products`, then `orders`, then the order-child tables
  (`order_items`, `order_payments`, `order_reviews`, `order_timetable`).

## Working style

- When asked for transformation/analysis code, give it in chat for the
  user to run in their own notebook, unless explicitly told to edit
  notebook cells directly.
- Follow systematic debugging (root-cause first, no guess-and-check fixes)
  for any data/load errors — this dataset has produced several genuine FK
  and join-semantics bugs, not flaky/environmental ones.
