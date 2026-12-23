# CDC: Postgres -> Debezium -> Kafka (sales schema, Dec 22-23)

Stack lives in `projects/sales-procurement-platform/cdc/`. Topics: `sales.sales.customers`, `.orders`, `.order_lines`.

| File | What it answers |
|---|---|
| `docker-compose.yml` | Postgres 16 (`wal_level=logical`), Kafka 3.9 KRaft, Debezium Connect 3.0, Kafka UI |
| `postgres/init/01_schema.sh` | Schema, `REPLICA IDENTITY FULL`, publication `dbz_publication`, least-privilege `debezium` role, seed rows |
| `connectors/postgres-sales.json` | pgoutput, slot `debezium_sales`, snapshot initial, tombstones, heartbeat |
| `simulator/order_simulator.py` | Generates c/u/d traffic: orders + lines, status moves, balance changes, line deletes |

## Why each piece exists
- `wal_level=logical` adds row-level detail to the WAL. At the default `replica`, a logical slot can't be created.
  Needs `max_replication_slots` and `max_wal_senders` >= 1, and a restart.
- Two Kafka listeners: `kafka:9092` for containers, `localhost:29092` for the laptop. A client reconnects to the
  *advertised* address, so one listener breaks either side after the first connection.
- `depends_on: service_healthy`: "started" is not "ready". Only helps at startup; later restarts need retries.
- `debezium` user: `REPLICATION` + `SELECT` only. The publication is created by the owner
  (`publication.autocreate.mode=disabled`). It can still read all of `sales`, so it is least privilege, not zero.
- `GRANT SELECT ON ALL TABLES` covers existing tables only. Fix: `ALTER DEFAULT PRIVILEGES` (run by the creating
  role) and `FOR TABLES IN SCHEMA` (PG15+). Snowflake equivalent: FUTURE grants.

## Reading a change event
- `op`: `r` snapshot read, `c` insert, `u` update, `d` delete. Treat `r` and `c` alike when building current state.
- `before` / `after`: insert has no before, delete has no after. A full `before` on updates needs `REPLICA IDENTITY FULL`.
- Delete is followed by a **tombstone** (same key, null value) so a compacted topic can drop the key. Consumers skip it.
- Order and dedupe by `source.lsn` (commit order from the WAL), not `updated_at` (app-set, forgettable, absent on deletes).
  `ts_ms` is connector processing time; `source.ts_ms` is commit time.

## Schema change test
`ALTER TABLE sales.orders ADD COLUMN channel TEXT` produced no event. The next change carried the field, and
`before` for old rows showed `channel: null`. DDL isn't captured; the publication has no column list, so new
columns flow but new tables do not. Downstream: add the column to the dbt staging model; old rows read null.

## Simulator
Weights: new order 40, status move 35, balance 12, line delete 8, new customer 5. One transaction per action.
`--seed` needs `setseed()` for Postgres `random()` and identical starting data. Deletes only hit `placed` orders
with more than one line (a real app wouldn't edit shipped or cancelled orders).

## Gotchas
- Git Bash rewrites `/opt/...` in `docker exec`: set `MSYS_NO_PATHCONV=1`. PowerShell: backtick continuation, `curl.exe`.
- `*.sh` must stay LF (root `.gitattributes`) or the init script fails with "bad interpreter".

## Interview points
- Why CDC over polling: deletes, intermediate states, trustworthy ordering (see `notes/cdc-vs-polling-updated-at.md`).
- Be able to explain WAL, replication slot (bookmark; unread slots hold WAL on disk), publication (which tables).
- Tombstones and `before`/`after` are the questions people stumble on; LSN vs `updated_at` is the ordering answer.
