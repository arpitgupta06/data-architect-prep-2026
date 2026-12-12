{{ config(severity='warn') }}

-- Counts lines still on the '-1' unknown member. Normally 0; a few can be a customer that
-- has not arrived yet (the next run re-keys them), a growing number is a broken join.
-- Warns (does not fail) whenever the count is above 0.
select
    count(*)                                           as unknown_lines,
    count(distinct l_orderkey)                         as unknown_orders,
    count(*) / nullif((select count(*) from {{ ref('fct_order_line') }}), 0) as share_of_lines
from {{ ref('fct_order_line') }}
where customer_sk = '-1'
having count(*) > 0
