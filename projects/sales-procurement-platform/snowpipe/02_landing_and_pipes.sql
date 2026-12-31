-- S3 cdc/ files -> RAW_CDC tables, through Snowpipe (Week 3).
-- Before: 01_storage_integration.sql is done and its 'list' test says success.
-- One table and one pipe per topic. The event is stored whole (VARIANT), so a new source column can't break the load.

use role accountadmin;
grant usage on integration s3_revision_cdc to role sysadmin;   -- harmless if 01 already did it

-- 1. Schema, readable by dbt through the same access role as RAW
use role sysadmin;
use warehouse wh_revision;
create schema if not exists revision.raw_cdc comment = 'Debezium events as received; append-only, one row per event';
use schema revision.raw_cdc;

grant usage on schema revision.raw_cdc to role ar_revision_raw_r;
grant select on all    tables in schema revision.raw_cdc to role ar_revision_raw_r;
grant select on future tables in schema revision.raw_cdc to role ar_revision_raw_r;

-- 2. Stage: the landing folder, reached through the integration (no keys in Snowflake)
create stage if not exists cdc_landing
  url = 's3://revision-raw-landing-ag-2026/cdc/'
  storage_integration = s3_revision_cdc
  file_format = (type = json);

list @cdc_landing;   -- expect the .jsonl.gz files the sink wrote

-- 3. Tables. loaded_at is the ingestion-time watermark for dbt; record is the Debezium event (op, before, after, source).
create table if not exists customers (
  record_key   variant,
  record       variant,
  kafka_offset number,
  kafka_ts     timestamp_tz,
  file_name    string,
  file_row     number,
  loaded_at    timestamp_ltz
);
create table if not exists orders      like customers;
create table if not exists order_lines like customers;

-- 4. Pipes. METADATA$START_SCAN_TIME, not CURRENT_TIMESTAMP: Snowflake evaluates the latter when it compiles
--    the load, so it can be hours too early.
create pipe if not exists customers_pipe auto_ingest = true as
copy into revision.raw_cdc.customers
from (
  select $1:key, $1:value, $1:offset::number, $1:timestamp::timestamp_tz,
         metadata$filename, metadata$file_row_number, metadata$start_scan_time
  from @revision.raw_cdc.cdc_landing/sales.sales.customers/
);

create pipe if not exists orders_pipe auto_ingest = true as
copy into revision.raw_cdc.orders
from (
  select $1:key, $1:value, $1:offset::number, $1:timestamp::timestamp_tz,
         metadata$filename, metadata$file_row_number, metadata$start_scan_time
  from @revision.raw_cdc.cdc_landing/sales.sales.orders/
);

create pipe if not exists order_lines_pipe auto_ingest = true as
copy into revision.raw_cdc.order_lines
from (
  select $1:key, $1:value, $1:offset::number, $1:timestamp::timestamp_tz,
         metadata$filename, metadata$file_row_number, metadata$start_scan_time
  from @revision.raw_cdc.cdc_landing/sales.sales.order_lines/
);

-- 5. Copy notification_channel (the same ARN on all three) into terraform.tfvars as snowpipe_queue_arn,
--    then run: terraform apply
show pipes in schema revision.raw_cdc;

-- 6. After the apply. Files that landed before the notification existed were never announced: queue them once.
--    REFRESH only covers files staged in the last 7 days.
alter pipe customers_pipe   refresh;
alter pipe orders_pipe      refresh;
alter pipe order_lines_pipe refresh;
