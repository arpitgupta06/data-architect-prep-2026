-- Grain: one row per change event on sales.customers (kafka_offset), NOT one row per customer.
-- Only names and types here. Picking the latest event per customer happens in cdc_customers_current.
with events as (
    select
        record_key,
        record,
        record:op::string                                         as op,
        -- a delete has no "after". iff, not coalesce: a JSON null isn't a SQL NULL, so coalesce would keep it
        iff(record:op::string = 'd', record:before, record:after) as row_image,
        kafka_offset,
        loaded_at
    from {{ source('revision_raw_cdc', 'customers') }}
)
select
    record_key:customer_id::number                                as customer_id,
    row_image:name::string                                        as name,
    row_image:segment::string                                     as segment,
    -- Debezium sends NUMERIC as text ("711.56", decimal.handling.mode=string). Strict cast on purpose:
    -- a bad value should fail the run, not turn into a quiet NULL.
    row_image:account_bal::number(12,2)                           as account_bal,    -- PII: masked in cdc_customers_current
    op,
    op = 'd'                                                      as is_deleted,
    record:source.lsn::number                                     as lsn,
    to_timestamp_ntz(record:source.ts_ms::number, 3)              as source_ts,      -- UTC
    kafka_offset,
    loaded_at
from events
