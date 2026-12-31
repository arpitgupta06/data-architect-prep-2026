-- The incremental table must equal a full recomputation from all events. Returns the customers that differ.
-- Compares lsn and is_deleted only: the same lsn means the same event, so every column matches. account_bal is
-- left out on purpose, because it is masked in the table and not in staging, so the two would never match.
with expected as (
    select customer_id, lsn, is_deleted
    from {{ ref('stg_cdc_customers') }}
    -- Only events the table could have seen: staging is a live view, so without this, files that load
    -- between the model run and this test would look like errors.
    where loaded_at <= (select max(loaded_at) from {{ ref('cdc_customers_current') }})
    qualify row_number() over (partition by customer_id order by lsn desc, kafka_offset desc) = 1
)
select
    coalesce(e.customer_id, c.customer_id) as customer_id,
    e.lsn as expected_lsn,
    c.lsn as actual_lsn
from expected e
full outer join {{ ref('cdc_customers_current') }} c
    on c.customer_id = e.customer_id
where e.customer_id is null
   or c.customer_id is null
   or e.lsn <> c.lsn
   or e.is_deleted <> c.is_deleted
