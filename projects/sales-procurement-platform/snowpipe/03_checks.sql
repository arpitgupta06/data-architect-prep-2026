-- Did everything arrive, once, and is it right?
use role sysadmin;
use warehouse wh_revision;
use schema revision.raw_cdc;

-- 1. Pipe health: executionState RUNNING, pendingFileCount back to 0
select system$pipe_status('revision.raw_cdc.orders_pipe');

-- 2. What each file loaded, and any errors
select file_name, status, row_count, first_error_message, last_load_time
from table(information_schema.copy_history(
  table_name => 'REVISION.RAW_CDC.ORDERS', start_time => dateadd(hour, -24, current_timestamp())))
order by last_load_time desc;

-- 3. Events by type
select 'customers' as t, record:op::string as op, count(*) as events from customers   group by all
union all
select 'orders',         record:op::string,       count(*)           from orders      group by all
union all
select 'order_lines',    record:op::string,       count(*)           from order_lines group by all
order by t, op;

-- 4. Reconcile with Postgres: rows that still exist = latest event per key, minus deletes.
--    Compare with, from the cdc folder (stop the simulator and wait about 2 minutes first):
--    docker exec cdc-postgres psql -U sales_admin -d sales -c "select (select count(*) from sales.customers) c, (select count(*) from sales.orders) o, (select count(*) from sales.order_lines) l"
with latest as (
  select 'customers' as t, record from customers
  qualify row_number() over (partition by record_key:customer_id::number
                             order by record:source.lsn::number desc, kafka_offset desc) = 1
  union all
  select 'orders', record from orders
  qualify row_number() over (partition by record_key:order_id::number
                             order by record:source.lsn::number desc, kafka_offset desc) = 1
  union all
  select 'order_lines', record from order_lines
  qualify row_number() over (partition by record_key:order_id::number, record_key:line_number::number
                             order by record:source.lsn::number desc, kafka_offset desc) = 1
)
select t, count_if(record:op::string <> 'd') as live_rows
from latest group by t order by t;

-- 5. Missing events: expect 0 rows. A gap right after a delete is the tombstone we drop on purpose.
select kafka_offset, prev_offset, prev_op, file_name
from (
  select kafka_offset, file_name,
         lag(kafka_offset)       over (order by kafka_offset) as prev_offset,
         lag(record:op::string)  over (order by kafka_offset) as prev_op
  from order_lines
)
where kafka_offset - prev_offset > iff(prev_op = 'd', 2, 1);
