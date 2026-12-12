-- Row count, quantity and net amount must match the source: no lines lost or duplicated.
with fct as (
    select count(*) as line_count, sum(quantity) as qty, sum(net_amount) as net
    from {{ ref('fct_order_line') }}
),
src as (
    select count(*) as line_count, sum(l_quantity) as qty,
           sum(l_extendedprice * (1 - l_discount)) as net
    from {{ source('revision_raw', 'lineitem') }}
)
select *
from fct
cross join src
where fct.line_count <> src.line_count
   or fct.qty <> src.qty
   or fct.net <> src.net
