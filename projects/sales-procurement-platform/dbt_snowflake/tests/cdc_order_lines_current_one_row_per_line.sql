-- (order_id, line_number) must be unique. Two columns, so the schema.yml "unique" test can't check it
-- (and dbt_utils is switched off in this project). Returns any key that appears more than once.
select order_id, line_number, count(*) as n
from {{ ref('cdc_order_lines_current') }}
group by order_id, line_number
having count(*) > 1
