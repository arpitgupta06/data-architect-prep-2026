/* 
A test that does exercise the fix: a late-arriving customer.

1. Insert a customer, say c_custkey = 999999999, into RAW.ORDERS with a 1998 date and one row in RAW.LINEITEM. The customer isn't in RAW.CUSTOMER yet.

2. dbt build: the line lands on '-1' and the new test warns.

3. Insert the customer into RAW.CUSTOMER and run dbt build again. The line should now carry the real customer_sk, even though its date is far outside the 3-day lookback.

4. Delete the test rows from the three RAW tables.
*/

-- Step 0: check the start state (expect 0 unknown lines).

select count(*) from revision.marts.fct_order_line where customer_sk = '-1';

-- Step 1: add an order and a line for a customer that doesn't exist yet. The order is dated 1995, far outside the lookback. It copies an existing order and line, with the keys replaced.
insert into revision.raw.orders
select * replace(999999999 as o_orderkey, 999999999 as o_custkey, '1998-07-01'::date as o_orderdate)
from revision.raw.orders
where o_orderkey = (select min(o_orderkey) from revision.raw.orders);

insert into revision.raw.lineitem
select * replace(999999999 as l_orderkey)
from revision.raw.lineitem
where l_linenumber = 1
    and l_orderkey = (select min(l_orderkey) from revision.raw.lineitem);

-- Step 2: run dbt build, then check.
-- dbt build --select fct_order_line --vars "{order_lookback_days: 60}"
select l_orderkey, l_linenumber, order_date, c_custkey, customer_sk
from revision.marts.fct_order_line where l_orderkey = 999999999;

-- Run the full build with the default 3-day lookback.
-- dbt build

-- Step 3: the customer arrives.
insert into revision.raw.customer
select * replace(999999999 as c_custkey, 'Customer#TEST' as c_name)
from revision.raw.customer where c_custkey = 1;

select customer_sk, c_custkey, effective_from, effective_to, is_current
from REVISION.MARTS.DIM_CUSTOMER where c_custkey = 999999999;

-- Step 4 Full Clean up
delete from REVISION.RAW.LINEITEM where l_orderkey = 999999999;
delete from REVISION.RAW.ORDERS   where o_orderkey = 999999999;
delete from REVISION.RAW.CUSTOMER where c_custkey  = 999999999;
delete from REVISION.MARTS.FCT_ORDER_LINE where l_orderkey = 999999999;
delete from REVISION.SNAPSHOTS.SNAP_CUSTOMER where c_custkey = 999999999;

-- run dbt build