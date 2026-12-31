# CDC stack: Postgres -> Debezium -> Kafka

Part of the sales & procurement platform (Week 3, Dec 23). Captures every insert, update and delete in
the orders database and publishes it as an event to Kafka. Dec 24: Kafka -> S3 -> Snowpipe -> dbt.

```
Postgres (sales.customers, orders, order_lines)
   | WAL (wal_level=logical, publication dbz_publication, replication slot)
   v
Kafka Connect + Debezium Postgres connector   (REST :8083)
   | one topic per table: sales.sales.customers, sales.sales.orders, sales.sales.order_lines
   v
Kafka (KRaft, single node)   <- Kafka UI :8080
```

## Files

| File | What it does |
| --- | --- |
| `docker-compose.yml` | Postgres 16 (logical WAL), Kafka 3.9 (KRaft), Debezium Connect 3.0, Kafka UI |
| `.env.example` | Copy to `.env` (git-ignored) and set passwords |
| `postgres/init/01_schema.sh` | First start only: schema, REPLICA IDENTITY FULL, publication, least-privilege `debezium` user, seed rows |
| `connectors/postgres-sales.json` | Debezium connector config |
| `simulator/order_simulator.py` | Python order simulator that generates inserts, updates and deletes |

## Run

```bash
cd projects/sales-procurement-platform/cdc
cp .env.example .env            # then edit the passwords
docker compose up -d
docker compose ps               # wait until postgres, kafka, connect show "healthy"
```

Check each layer:

```bash
# Postgres: logical decoding on? publication there?
docker exec -it cdc-postgres psql -U sales_admin -d sales -c "show wal_level;" -c "select * from pg_publication_tables;"
# Connect: up, and is the Debezium Postgres plugin installed?
curl -s http://localhost:8083/connector-plugins | grep -i postgres
# Kafka UI
open http://localhost:8080
```

`docker compose down` keeps the Postgres data (named volume). `docker compose down -v` wipes it, and the init
script runs again on the next start.

## Windows notes

- Docker Desktop with the WSL 2 backend; give it ~4 GB RAM (Kafka + Connect are JVMs).
- `01_schema.sh` must keep LF line endings or Postgres fails with "bad interpreter". `.gitattributes`
  forces `*.sh text eol=lf`.

## Versions

Pinned: postgres:16, apache/kafka:3.9.0, quay.io/debezium/connect:3.0. Kafka UI uses `latest`.
Check for newer stable tags before a demo, and pin what you test.

## Register the Debezium connector

After changing `docker-compose.yml`, recreate Connect so it picks up the config provider:
`docker compose up -d connect`

```powershell
# PowerShell: use curl.exe (plain "curl" is an alias for Invoke-WebRequest)
curl.exe -X POST -H "Content-Type: application/json" --data "@connectors/postgres-sales.json" http://localhost:8083/connectors
curl.exe http://localhost:8083/connectors/postgres-sales/status      # connector + task should be RUNNING
```

Check the replication slot in Postgres:
```bash
docker exec -it cdc-postgres psql -U sales_admin -d sales -c "select slot_name, active, restart_lsn from pg_replication_slots;"
```

### What each setting does (JSON can't hold comments)

| Setting | Value | Why |
| --- | --- | --- |
| `plugin.name` | `pgoutput` | Postgres's built-in logical decoding plugin; nothing to install |
| `database.password` | `${env:DEBEZIUM_PASSWORD}` | Resolved from Connect's environment by EnvVarConfigProvider; no secret in the file |
| `topic.prefix` | `sales` | Topics are `<prefix>.<schema>.<table>`: `sales.sales.orders` |
| `table.include.list` | 3 tables | Capture only what we need |
| `publication.autocreate.mode` | `disabled` | The publication was created by the table owner; `debezium` can't create one |
| `slot.name` | `debezium_sales` | The connector's bookmark in the WAL |
| `snapshot.mode` | `initial` | First start: read existing rows (`op = r`), then stream changes |
| `decimal.handling.mode` | `string` | NUMERIC as `"1501.20"` instead of base64-encoded bytes; cast in dbt |
| `tombstones.on.delete` | `true` | After a delete event, send a null-value message so compacted topics drop the key |
| `heartbeat.interval.ms` | `10000` | Regular heartbeats let the slot's position advance, limiting WAL build-up |
| converters `schemas.enable` | `false` | Plain JSON payloads (no schema envelope) to keep events readable |

### Make some changes and watch them arrive (Kafka UI -> Topics)

```sql
-- docker exec -it cdc-postgres psql -U sales_admin -d sales -c 'INSERT INTO sales.orders (order_id, customer_id, status, order_date) VALUES (1003, 2, ''placed'', CURRENT_DATE);'
INSERT INTO sales.orders (order_id, customer_id, status, order_date) VALUES (1003, 2, 'placed', CURRENT_DATE);

/*
docker exec -it cdc-postgres psql -U sales_admin -d sales `
  -c "UPDATE sales.orders SET status = 'paid', updated_at = now() WHERE order_id = 1003;" `
  -c "UPDATE sales.orders SET status = 'shipped', updated_at = now() WHERE order_id = 1003;" `
  -c "DELETE FROM sales.order_lines WHERE order_id = 1001 AND line_number = 2;" `
  -c "UPDATE sales.customers SET account_bal = -250.00, updated_at = now() WHERE customer_id = 1;"
*/

UPDATE sales.orders SET status = 'paid',    updated_at = now() WHERE order_id = 1003;
UPDATE sales.orders SET status = 'shipped', updated_at = now() WHERE order_id = 1003;
DELETE FROM sales.order_lines WHERE order_id = 1001 AND line_number = 2;
UPDATE sales.customers SET account_bal = -250.00, updated_at = now() WHERE customer_id = 1;
```

## Order simulator

`simulator/order_simulator.py` plays the orders application: it writes realistic changes into Postgres, and
Debezium turns each committed transaction into events. Use it instead of typing SQL by hand.

```bash
cd simulator
pip install -r requirements.txt
python order_simulator.py                              # ~2 actions/sec until Ctrl-C
python order_simulator.py --rate 10 --count 200 --seed 42
```

It reads `POSTGRES_ADMIN_USER` / `POSTGRES_ADMIN_PASSWORD` from `cdc/.env`; override with `PGHOST`, `PGPORT`,
`PGDATABASE`, `PGUSER`, `PGPASSWORD`. Each action is one transaction:

| Action | Weight | Events |
| --- | --- | --- |
| New order with 1-4 lines (one transaction) | 40% | `c` on `orders` and `order_lines` |
| Order status `placed` -> `paid` -> `shipped` (10% cancelled instead) | 35% | `u` on `orders` |
| Customer balance change | 12% | `u` on `customers` |
| Remove a line from a `placed` order that has more than one line | 8% | `d` + tombstone on `order_lines` |
| New customer | 5% | `c` on `customers` |

Notes:
- `--seed` makes runs repeatable (it also seeds Postgres's `random()` via `setseed`), but only from identical
  starting data, e.g. two freshly initialised databases.
- Deletes are rarer than the weight suggests: few orders are `placed` with more than one line, and an action
  that finds nothing to do is skipped.
- It creates no tables. It needs `postgres/init/01_schema.sh` to have run. `docker compose down -v` resets the data.

## Kafka -> S3 sink

`connect/Dockerfile` adds the Aiven S3 sink plugin to the Debezium image. The connector `s3-landing` reads the three
topics and writes gzipped JSON lines about once a minute (`offset.flush.interval.ms`, default 60 s):

`cdc/<topic>/<yyyy>/<MM>/<dd>/<HH>/<partition>-<first offset>.jsonl.gz`

Before: `terraform apply` in `infra/terraform`, then put the keys of the IAM user `kafka-s3-sink` in `.env`
(see `.env.example`).

```powershell
docker compose up -d --build
curl.exe -X POST -H "Content-Type: application/json" --data "@connectors/postgres-sales.json" http://localhost:8083/connectors
curl.exe -X POST -H "Content-Type: application/json" --data "@connectors/s3-landing.json" http://localhost:8083/connectors
curl.exe http://localhost:8083/connectors/s3-landing/status
```

| Setting | Why |
| --- | --- |
| `format.output.fields: key,value,offset,timestamp` | The offset proves nothing is missing and breaks ties when picking the latest event |
| `format.output.fields.value.encoding: none` | The default is base64, which Snowflake can't query as JSON |
| `transforms: dropTombstones` | Tombstones only matter for Kafka compaction. The `d` event before each one already carries the delete |
| `${env:...}` | Keys come from `.env`, not from this repo |

**Kafka data is now in the `kafkadata` volume.** Without it, `docker compose down` deleted the topics and offsets started
again at 0. New files could then reuse old names, and Snowpipe skips a file name it has already loaded in the last
14 days, even if the content changed. `docker compose down -v` still wipes everything: after that, empty `cdc/` and
recreate the pipes and RAW_CDC tables.
