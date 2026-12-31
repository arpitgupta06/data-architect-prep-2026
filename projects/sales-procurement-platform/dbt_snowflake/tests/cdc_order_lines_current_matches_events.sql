-- The incremental table must equal a full recomputation from all events. Returns the lines that differ.
with expected as (
    select order_id, line_number, lsn, is_deleted
    from {{ ref('stg_cdc_order_lines') }}
    -- Only events the table could have seen: staging is a live view, so without this, files that load
    -- between the model run and this test would look like errors.
    where loaded_at <= (select max(loaded_at) from {{ ref('cdc_order_lines_current') }})
    qualify row_number() over (partition by order_id, line_number order by lsn desc, kafka_offset desc) = 1
)
select
    coalesce(e.order_id, c.order_id)       as order_id,
    coalesce(e.line_number, c.line_number) as line_number,
    e.lsn as expected_lsn,
    c.lsn as actual_lsn
from expected e
full outer join {{ ref('cdc_order_lines_current') }} c
    on  c.order_id    = e.order_id
    and c.line_number = e.line_number
where e.order_id is null
   or c.order_id is null
   or e.lsn <> c.lsn
   or e.is_deleted <> c.is_deleted
