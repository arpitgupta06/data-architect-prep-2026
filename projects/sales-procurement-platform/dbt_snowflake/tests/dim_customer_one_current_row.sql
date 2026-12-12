-- Every customer (including the -1 member) has exactly one current row,
-- except customers deleted in the source: hard_deletes='invalidate' closes their last
-- version, so they have zero current rows and exactly one is_deleted row instead.
-- Returns offenders; the test passes when this returns 0 rows.
select
    c_custkey,
    count_if(is_current) as current_rows,
    count_if(is_deleted) as deleted_rows
from {{ ref('dim_customer') }}
group by 1
having count_if(is_current) + count_if(is_deleted) <> 1
