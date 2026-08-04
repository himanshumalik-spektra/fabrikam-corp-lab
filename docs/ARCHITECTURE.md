# Fabrikam Corp Backend - Architecture

## Context

Fabrikam Corp runs an online electronics store. The public REST API (a separate
repository) is a thin HTTP layer that validates requests and delegates to the
functions in this repository. All persistence is SQLite in development and
PostgreSQL in production, accessed through the same `sqlite3`-style calls.

```
   Browser / mobile app
            |
            v
   Public REST API layer          (separate repo)
            |
            v
   +------------------------------------------+
   |  app.py     accounts, catalog, orders,   |
   |             export, reporting            |
   |     |             |            |         |
   |     v             v            v         |
   |  pricing.py   inventory.py   utils.py    |
   +------------------------------------------+
            |
            v
   SQLite / PostgreSQL  (schema.sql)
```

## Modules

### `app.py`

The only module that talks to the database. Responsibilities:

| Function | Purpose |
|---|---|
| `get_db_connection` | Opens a new connection per call |
| `authenticate_user` | Username and password login |
| `register_user` | Creates a customer account |
| `get_user_by_email` | Single-user lookup |
| `get_product_catalog` | Catalog listing with optional category filter |
| `search_products` | Free-text catalog search |
| `process_order` | Writes an order and its line items, prices it via `pricing` |
| `get_recent_orders` | Order history for the account page |
| `export_user_data` | GDPR subject access export |
| `update_inventory` | Adjusts stock counts |
| `delete_user` | Account deletion |
| `generate_report` | Sales and inventory reporting |

### `pricing.py`

Pure functions, no database access. Turns a list of line item dicts into the
amount a customer pays: subtotal, order-level discount, regional sales tax,
shipping, and loyalty point redemption.

### `inventory.py`

Pure functions over product dicts and warehouse count dicts. Answers "can we
fulfil this?", "should we reorder?", and "how much stock do we hold?".

### `utils.py`

Cross-cutting helpers: email validation, password hashing, outbound
notifications, maintenance task execution, configuration parsing, and display
formatting.

## Data Flow: Placing an Order

1. API layer receives `POST /orders` and calls `app.process_order`.
2. `process_order` opens a connection and loops over the requested product ids.
3. For each product it reads the name and price, then writes an `order_items`
   row.
4. It builds a list of line items and calls `pricing.calculate_order_total` to
   price the basket.
5. It writes the `orders` row and commits.
6. `inventory.reserve_stock` is expected to run next, but is not yet wired in -
   stock is currently adjusted by an operations batch job calling
   `app.update_inventory`.

## Known Gaps and Technical Debt

These are tracked in the Issues tab and reviewed at each sprint planning:

- **Data access:** every function opens and closes its own connection. There is
  no pooling, and error paths do not always close cleanly.
- **Query construction:** most queries are built with Python string formatting
  rather than parameter binding.
- **Catalog:** no pagination, and catalog search has no supporting index.
- **Authentication:** no rate limiting, no account lockout, no password policy.
- **Secrets:** the session signing key is committed to the repository.
- **Observability:** no structured logging and no audit trail on personal-data
  access, which blocks the GDPR compliance sign-off.
- **API contract:** no OpenAPI specification, so the frontend team discovers
  parameters by asking.
- **Testing:** `tests/test_pricing.py` covers formatting and shipping helpers
  only. Checkout maths, inventory logic, and the database layer are untested.
