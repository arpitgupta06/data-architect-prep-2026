-- Grain: one row per order (order_id), in its latest known state. Deleted orders stay, with is_deleted = true.
{{
  config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='order_id',
    on_schema_change='append_new_columns'
  )
}}

with new_events as (
    select * from {{ ref('stg_cdc_orders') }}
    {% if is_incremental() %}
    -- Load time, not order_date: an old order that changes today is still picked up (the late-arriving fix).
    -- The 1-hour overlap covers files that were being loaded while the last run read the table. Re-reading is safe.
    where loaded_at >= (
        select dateadd(hour, -{{ var('cdc_lookback_hours', 1) }}, max(loaded_at)) from {{ this }}
    )
    {% endif %}
),

latest as (
    select * from new_events
    qualify row_number() over (partition by order_id order by lsn desc, kafka_offset desc) = 1
)

select l.*
from latest l
{% if is_incremental() %}
-- Snowpipe doesn't load files in order, so "latest in this batch" can be older than what is already here.
-- Without this guard, the merge would put an old status back, or bring a deleted order back to life.
left join {{ this }} t
    on t.order_id = l.order_id
where t.order_id is null
   or l.lsn > t.lsn
   or (l.lsn = t.lsn and l.kafka_offset > t.kafka_offset)
{% endif %}
