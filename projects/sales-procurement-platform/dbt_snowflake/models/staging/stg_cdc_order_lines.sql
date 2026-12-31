-- Grain: one row per change event on sales.order_lines (kafka_offset), NOT one row per line.
-- Key is two columns: (order_id, line_number). Picking the latest event per line happens in cdc_order_lines_current.
with events as (
    select
        record_key,
        record,
        record:op::string                                         as op,
        -- a delete has no "after". iff, not coalesce: a JSON null isn't a SQL NULL, so coalesce would keep it
        iff(record:op::string = 'd', record:before, record:after) as row_image,
        kafka_offset,
        loaded_at
    from {{ source('revision_raw_cdc', 'order_lines') }}
)
select
    record_key:order_id::number                                   as order_id,
    record_key:line_number::number                                as line_number,
    row_image:part_id::number                                     as part_id,
    -- Debezium sends NUMERIC as text. Strict casts: a bad value fails the run instead of becoming NULL.
    row_image:quantity::number(12,2)                              as quantity,
    row_image:unit_price::number(12,2)                            as unit_price,
    row_image:discount::number(4,2)                               as discount,       -- same precision as Postgres numeric(4,2)
    op,
    op = 'd'                                                      as is_deleted,
    record:source.lsn::number                                     as lsn,
    to_timestamp_ntz(record:source.ts_ms::number, 3)              as source_ts,      -- UTC
    kafka_offset,
    loaded_at
from events
