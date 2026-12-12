-- Grain: one row per order (o_orderkey).
-- o_totalprice is left out on purpose: joined to line grain it would be counted once per line.
select
    o_orderkey,
    o_custkey,
    o_orderdate
from {{ source('revision_raw', 'orders') }}
