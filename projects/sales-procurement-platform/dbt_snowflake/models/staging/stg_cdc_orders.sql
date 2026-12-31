-- Grain: one row per change event on sales.orders (kafka_offset), NOT one row per order.
-- Only names and types here. Picking the latest event per order happens in cdc_orders_current.
with events as (
    select
        record_key,
        record,
        record:op::string                                         as op,
        -- a delete has no "after". iff, not coalesce: a JSON null isn't a SQL NULL, so coalesce would keep it
        iff(record:op::string = 'd', record:before, record:after) as row_image,
        kafka_offset,
        loaded_at
    from {{ source('revision_raw_cdc', 'orders') }}
)
select
    record_key:order_id::number                                   as order_id,
    row_image:customer_id::number                                 as customer_id,
    row_image:status::string                                      as status,
    dateadd(day, row_image:order_date::number, '1970-01-01'::date) as order_date,   -- Debezium sends dates as days since 1970
    row_image:channel::string                                     as channel,        -- added Dec 23: null for older rows
    op,
    op = 'd'                                                      as is_deleted,
    record:source.lsn::number                                     as lsn,
    to_timestamp_ntz(record:source.ts_ms::number, 3)              as source_ts,      -- UTC
    kafka_offset,
    loaded_at
from events
