#!/bin/bash
# Runs once, on the first start of an empty Postgres volume (docker-entrypoint-initdb.d).
# A .sh wrapper (not .sql) so the Debezium password comes from the environment, not the repo.
set -euo pipefail

psql -v ON_ERROR_STOP=1 -v dbz_pw="$DEBEZIUM_PASSWORD" \
     --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<'SQL'

-- ---------------------------------------------------------------------------
-- Application schema: a small orders system (sales side of TPC-H, simplified)
-- ---------------------------------------------------------------------------
CREATE SCHEMA sales;

CREATE TABLE sales.customers (
    customer_id   INTEGER PRIMARY KEY,
    name          TEXT        NOT NULL,
    segment       TEXT        NOT NULL,          -- like TPC-H c_mktsegment
    account_bal   NUMERIC(12,2) NOT NULL,        -- drives credit_category downstream
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE sales.orders (
    order_id      INTEGER PRIMARY KEY,
    customer_id   INTEGER     NOT NULL REFERENCES sales.customers(customer_id),
    status        TEXT        NOT NULL CHECK (status IN ('placed','paid','shipped','cancelled')),
    order_date    DATE        NOT NULL,
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE sales.order_lines (
    order_id      INTEGER     NOT NULL REFERENCES sales.orders(order_id) ON DELETE CASCADE,
    line_number   INTEGER     NOT NULL,
    part_id       INTEGER     NOT NULL,
    quantity      NUMERIC(12,2) NOT NULL,
    unit_price    NUMERIC(12,2) NOT NULL,
    discount      NUMERIC(4,2)  NOT NULL DEFAULT 0,
    PRIMARY KEY (order_id, line_number)
);

-- Full "before" images for UPDATE/DELETE events (default gives only the primary key).
ALTER TABLE sales.customers   REPLICA IDENTITY FULL;
ALTER TABLE sales.orders      REPLICA IDENTITY FULL;
ALTER TABLE sales.order_lines REPLICA IDENTITY FULL;

-- Publication = which tables logical decoding exposes. Created here by the owner,
-- so the Debezium user doesn't need ownership (connector: publication.autocreate.mode=disabled).
CREATE PUBLICATION dbz_publication FOR TABLE sales.customers, sales.orders, sales.order_lines;

-- ---------------------------------------------------------------------------
-- Least-privilege user for Debezium (same idea as TR_DBT and the IAM roles)
--   REPLICATION: read the WAL through a replication slot
--   SELECT:      the initial snapshot reads existing rows
--   nothing else: no INSERT/UPDATE/DELETE, no superuser
-- ---------------------------------------------------------------------------
CREATE ROLE debezium WITH LOGIN REPLICATION PASSWORD :'dbz_pw';
GRANT CONNECT ON DATABASE sales TO debezium;
GRANT USAGE ON SCHEMA sales TO debezium;
GRANT SELECT ON ALL TABLES IN SCHEMA sales TO debezium;

-- Seed data so the snapshot has something to read
INSERT INTO sales.customers (customer_id, name, segment, account_bal) VALUES
  (1, 'Customer#000000001', 'BUILDING',   711.56),
  (2, 'Customer#000000002', 'AUTOMOBILE', 121.65),
  (3, 'Customer#000000003', 'AUTOMOBILE', 7498.12);

INSERT INTO sales.orders (order_id, customer_id, status, order_date) VALUES
  (1001, 1, 'placed', CURRENT_DATE),
  (1002, 3, 'paid',   CURRENT_DATE - 1);

INSERT INTO sales.order_lines (order_id, line_number, part_id, quantity, unit_price, discount) VALUES
  (1001, 1, 155190, 17, 1501.20, 0.04),
  (1001, 2,  67310, 36,  875.40, 0.09),
  (1002, 1,  63700,  8, 2100.00, 0.00);
SQL
