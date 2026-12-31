-- Grain: one row per customer (customer_id), in its latest known state. Deleted customers stay, with is_deleted = true.
-- account_bal is PII: masked by REVISION.GOVERNANCE.MASK_ACCTBAL, the same policy as customer_balance.
-- The post-hook uses FORCE, unlike customer_balance: this table is NOT recreated on every run, so the column may
-- already carry the policy. Plain SET would error on the second run; FORCE swaps it in. It is still needed after
-- a full refresh, which does recreate the table and drops the policy.
{{
  config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='customer_id',
    on_schema_change='append_new_columns',
    post_hook="alter table {{ this }} modify column account_bal set masking policy revision.governance.mask_acctbal force"
  )
}}

with new_events as (
    select * from {{ ref('stg_cdc_customers') }}
    {% if is_incremental() %}
    -- Load time, not any business date: an old customer that changes today is still picked up.
    -- The overlap covers files that were being loaded while the last run read the table. Re-reading is safe.
    where loaded_at >= (
        select dateadd(hour, -{{ var('cdc_lookback_hours', 1) }}, max(loaded_at)) from {{ this }}
    )
    {% endif %}
),

latest as (
    select * from new_events
    qualify row_number() over (partition by customer_id order by lsn desc, kafka_offset desc) = 1
)

select l.*
from latest l
{% if is_incremental() %}
-- Snowpipe doesn't load files in order, so "latest in this batch" can be older than what is already here.
-- Without this guard, the merge would put an old balance back, or bring a deleted customer back to life.
left join {{ this }} t
    on t.customer_id = l.customer_id
where t.customer_id is null
   or l.lsn > t.lsn
   or (l.lsn = t.lsn and l.kafka_offset > t.kafka_offset)
{% endif %}
