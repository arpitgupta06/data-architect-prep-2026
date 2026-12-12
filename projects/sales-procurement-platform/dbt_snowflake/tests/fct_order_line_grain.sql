-- One row per (l_orderkey, l_linenumber). A fan-out in the point-in-time join shows up here.
select l_orderkey, l_linenumber, count(*) as copies
from {{ ref('fct_order_line') }}
group by 1, 2
having count(*) > 1
