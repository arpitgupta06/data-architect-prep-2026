-- Grain: one row per order line (l_orderkey, l_linenumber).
select
    l_orderkey,
    l_linenumber,
    l_partkey,
    l_suppkey,
    l_quantity,
    l_extendedprice,
    l_discount,
    l_tax
from {{ source('revision_raw', 'lineitem') }}
