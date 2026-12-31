-- Did every file in S3 reach Snowflake? Compares the files in the stage with what COPY_HISTORY says was loaded.
-- Run after 03_checks.sql. Needs the pipes from 02 and some loaded data.
-- Reach: COPY_HISTORY in INFORMATION_SCHEMA keeps 14 days; the sink's lifecycle rule deletes S3 files after 30.
use role sysadmin;
use warehouse wh_revision;
use schema revision.raw_cdc;

-- 1. Snapshot the files that are in S3 now. RESULT_SCAN must run right after LIST, in the same session.
list @cdc_landing;
create or replace temporary table s3_files as
select
  regexp_substr("name", 'sales[.]sales[.][^/]+/.*')                       as file_path,   -- same shape in LIST and COPY_HISTORY
  "size"                                                                   as size_bytes,
  try_to_timestamp_ntz("last_modified", 'DY, DD MON YYYY HH24:MI:SS "GMT"') as last_modified_utc
from table(result_scan(last_query_id()));

-- 2. Every load attempt in the last 14 days, all three tables. A file can have several rows (retries).
create or replace temporary table loads as
select 'customers'   as tbl, file_name, status, row_count, row_parsed, error_count, first_error_message, last_load_time
from table(information_schema.copy_history(table_name => 'REVISION.RAW_CDC.CUSTOMERS',   start_time => dateadd(day, -14, current_timestamp())))
union all
select 'orders',       file_name, status, row_count, row_parsed, error_count, first_error_message, last_load_time
from table(information_schema.copy_history(table_name => 'REVISION.RAW_CDC.ORDERS',      start_time => dateadd(day, -14, current_timestamp())))
union all
select 'order_lines',  file_name, status, row_count, row_parsed, error_count, first_error_message, last_load_time
from table(information_schema.copy_history(table_name => 'REVISION.RAW_CDC.ORDER_LINES', start_time => dateadd(day, -14, current_timestamp())));

-- 3. In S3 but never loaded: expect 0 rows. Files under 5 minutes old may still be in flight.
--    Fix: alter pipe <pipe> refresh;   (files from the last 7 days; already-loaded files are skipped)
select s.file_path, s.size_bytes, s.last_modified_utc
from s3_files s
left join (select distinct regexp_substr(file_name, 'sales[.]sales[.][^/]+/.*') as file_path
           from loads where status = 'Loaded') l using (file_path)
where l.file_path is null
  and s.last_modified_utc < dateadd(minute, -5, sysdate())
order by s.last_modified_utc;

-- 4. Load attempted but not clean: expect 0 rows. Snowpipe's default is SKIP_FILE, so the pipe still looks healthy.
--    Read first_error_message, fix the cause, then refresh (or a manual COPY INTO, see the note below).
select tbl, file_name, status, row_parsed, row_count, error_count, first_error_message, last_load_time
from loads
where status <> 'Loaded'
  and file_name not in (select file_name from loads where status = 'Loaded')   -- ignore failures a retry already fixed
order by last_load_time desc;

-- 5. Loaded, but fewer rows in the table than COPY_HISTORY reported: expect 0 rows.
with in_table as (
  select 'customers' as tbl, file_name, count(*) as n from customers   group by file_name
  union all select 'orders',      file_name, count(*) from orders      group by file_name
  union all select 'order_lines', file_name, count(*) from order_lines group by file_name
)
select l.tbl, l.file_name, l.row_count as reported, coalesce(t.n, 0) as in_table
from loads l
left join in_table t on t.tbl = l.tbl and t.file_name = l.file_name
where l.status = 'Loaded' and coalesce(t.n, 0) < l.row_count;

-- 6. Loaded more than once (same file, two successful loads): duplicates in RAW. dbt dedupes on topic + kafka_offset.
select tbl, file_name, count(*) as times_loaded
from loads where status = 'Loaded'
group by tbl, file_name having count(*) > 1;

-- Note on manual repair: a manual COPY INTO and a pipe keep SEPARATE load histories. Only COPY files that
-- section 3 lists as missing, or they load twice. For files older than 7 days (REFRESH can't see them) use
-- COPY INTO with the same SELECT as the pipe and a PATTERN for just those files.
