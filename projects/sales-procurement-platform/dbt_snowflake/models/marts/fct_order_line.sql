-- Grain: one row per order line (l_orderkey, l_linenumber).
{{
  config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key=['l_orderkey', 'l_linenumber'],
    on_schema_change='fail'
  )
}}

with orders as (
    select * from {{ ref('stg_orders') }}
    {% if is_incremental() %}
    -- No updated_at in TPC-H, so the watermark is the order date, with a lookback for late rows.
    -- Orders older than the lookback that arrive late need a --full-refresh.
    -- Reprocessed on every run: (1) orders inside the lookback window, plus anything newer;
    -- (2) orders with a line still on the '-1' unknown member, so merge can re-key them
    --     once the late-arriving customer is in dim_customer, whatever the order date.
    where o_orderdate >= (
        select dateadd(day, -{{ var('order_lookback_days', 3) }}, max(order_date)) from {{ this }}
    )
       or o_orderkey in (
        select l_orderkey from {{ this }} where customer_sk = '-1'
    )
    {% endif %}
),

lines as (
    select * from {{ ref('stg_order_line') }}
),

customers as (
    select customer_sk, c_custkey, effective_from, effective_to
    from {{ ref('dim_customer') }}
)

select
    l.l_orderkey,
    l.l_linenumber,
    o.o_orderdate                                       as order_date,
    o.o_custkey                                         as c_custkey,
    -- no version covers the date (unknown or deleted customer) -> -1 member
    coalesce(c.customer_sk, '-1')                       as customer_sk,
    l.l_partkey,
    l.l_suppkey,
    l.l_quantity                                        as quantity,
    l.l_extendedprice * (1 - l.l_discount)              as net_amount,
    l.l_extendedprice * (1 - l.l_discount) * (1 + l.l_tax) as amount_incl_tax
from lines l
inner join orders o
    on o.o_orderkey = l.l_orderkey
left join customers c
    on  c.c_custkey = o.o_custkey
    and o.o_orderdate >= c.effective_from      -- half-open interval [from, to)
    and o.o_orderdate <  c.effective_to
