--a) What's the grain of LINEITEM
-- One row per [business event], identified by [natural key]

SELECT * FROM REVISION.RAW.LINEITEM LIMIT 100;

SELECT L_ORDERKEY, COUNT(L_LINENUMBER) FROM REVISION.RAW.LINEITEM GROUP BY L_ORDERKEY;

SELECT COUNT(*) AS TOTAL_ROWS,
COUNT(DISTINCT L_ORDERKEY) UNIQUE_ORDERS, 
COUNT(DISTINCT L_PARTKEY, L_ORDERKEY) AS UNIQUE_PART_ORDERS,
COUNT(DISTINCT L_LINENUMBER, L_ORDERKEY) AS UNIQUE_LINE_ORDERS
FROM REVISION.RAW.LINEITEM;

--b) ORDERS has O_TOTALPRICE, and LINEITEM has L_EXTENDEDPRICE and L_DISCOUNT. If you build a fact table at line-item grain, should O_TOTALPRICE go in it? What goes wrong if it does?

SELECT * FROM REVISION.RAW.ORDERS LIMIT 10;
SELECT * FROM REVISION.RAW.LINEITEM LIMIT 10;

-- Total order value, counted from ORDERS (one row per order)
SELECT SUM(O_TOTALPRICE) AS from_orders
FROM REVISION.RAW.ORDERS;

-- The same total, after putting O_TOTALPRICE on every line item
SELECT SUM(o.O_TOTALPRICE) AS from_line_grain
FROM REVISION.RAW.LINEITEM l
JOIN REVISION.RAW.ORDERS o ON o.O_ORDERKEY = l.L_ORDERKEY;

SELECT L.L_ORDERKEY,
O.O_TOTALPRICE,
L.L_EXTENDEDPRICE,
L.L_DISCOUNT 
FROM REVISION.RAW.LINEITEM L
JOIN REVISION.RAW.ORDERS O
ON O.O_ORDERKEY = L.L_ORDERKEY
LIMIT 100; 

-- WRONG: O_TOTALPRICE repeats once per line  and one order might have multiple lineitem
SELECT SUM(o.o_totalprice)
FROM orders o
JOIN lineitem l ON l.l_orderkey = o.o_orderkey;

-- check the grain
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT l_orderkey) AS orders,
       COUNT(DISTINCT l_orderkey || '-' || l_linenumber) AS lines
FROM lineitem;
-- rows = lines (proves the grain is order + line number)

-- fct_sales: grain = one row per order line item
SELECT
    l.l_orderkey, l.l_linenumber,        -- unique key
    o.o_custkey, l.l_partkey, l.l_suppkey,
    o.o_orderdate, l.l_shipdate,
    l.l_quantity,
    l.l_extendedprice * (1 - l.l_discount) AS net_revenue
FROM lineitem l
JOIN orders o ON o.o_orderkey = l.l_orderkey;

select l_orderkey,
count(l_linenumber)
from lineitem group by l_orderkey;
