-- Grain: one row per order line (order_id, line_number), in its latest known state.
-- Deleted lines stay, with is_deleted = true, so a late older event can't bring them back.
{{
  config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key=['order_id', 'line_number'],
    on_schema_change='append_new_columns'
  )
}}

with new_events as (
    select * from {{ ref('stg_cdc_order_lines') }}
    {% if is_incremental() %}
    -- Load time, not order_date: an old line that changes today is still picked up (the late-arriving fix).
    -- The overlap covers files that were being loaded while the last run read the table. Re-reading is safe.
    where loaded_at >= (
        select dateadd(hour, -{{ var('cdc_lookback_hours', 1) }}, max(loaded_at)) from {{ this }}
    )
    {% endif %}
),

latest as (
    select * from new_events
    -- both key columns: partitioning by order_id alone would keep one line per order
    qualify row_number() over (partition by order_id, line_number order by lsn desc, kafka_offset desc) = 1
)

select l.*
from latest l
{% if is_incremental() %}
-- Snowpipe doesn't load files in order: don't let an older event overwrite a newer one, or revive a deleted line.
left join {{ this }} t
    on  t.order_id    = l.order_id
    and t.line_number = l.line_number
where t.order_id is null
   or l.lsn > t.lsn
   or (l.lsn = t.lsn and l.kafka_offset > t.kafka_offset)
{% endif %}
