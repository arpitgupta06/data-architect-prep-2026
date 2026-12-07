# Granularity (grain) using TPCH_SF1

**Grain = what one row in a table represents.** It's the most basic modeling decision, and you should state it as a sentence: "one row per ___".

## Grain of each TPCH table

| Table | One row = | Rows (SF1) |
|---|---|---|
| REGION | one region | 5 |
| NATION | one nation | 25 |
| CUSTOMER | one customer | 150K |
| SUPPLIER | one supplier | 10K |
| PART | one part | 200K |
| PARTSUPP | one part supplied by one supplier | 800K |
| ORDERS | one order (header) | 1.5M |
| LINEITEM | one product line within one order | ~6M |

The same business event, a sale, exists at two grains: `ORDERS` is one row per order, and `LINEITEM` is one row per item in the order. Order 1 might have 4 line items, so it appears once in `ORDERS` and 4 times in `LINEITEM`.

## Why grain matters: the fan-out problem

`O_TOTALPRICE` lives in `ORDERS` (order grain). If you join to `LINEITEM` (finer grain) and sum it, you get wrong numbers:

```sql
-- WRONG: O_TOTALPRICE repeats once per line item
SELECT SUM(o.o_totalprice)
FROM orders o
JOIN lineitem l ON l.l_orderkey = o.o_orderkey;
```

An order with 4 lines gets counted 4 times. The result is inflated, and no error is raised. It's one of the most common silent bugs in analytics.

Correct options:

```sql
-- Option 1: aggregate at the right grain, no join
SELECT SUM(o_totalprice) FROM orders;

-- Option 2: compute from the finest grain
SELECT SUM(l_extendedprice * (1 - l_discount)) FROM lineitem;
```

You can check the grain yourself:

```sql
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT l_orderkey) AS orders,
       COUNT(DISTINCT l_orderkey || '-' || l_linenumber) AS lines
FROM snowflake_sample_data.tpch_sf1.lineitem;
-- rows = lines (proves the grain is order + line number)
```

## Why decide it at the start

1. **It decides what you can answer.** If your fact table is at order grain, you can never answer "which part sold most?" because the item detail is gone. You can always roll finer data up to coarser, but you can't go the other way.
2. **It defines the primary key.** `LINEITEM`'s key is (orderkey, linenumber) because of its grain. If you can't state the grain, you can't define a unique key or test for duplicates.
3. **It decides which measures and dimensions fit.** Quantity and extended price fit at line grain. `O_TOTALPRICE` doesn't, because it belongs to the order. Part and supplier fit at line grain, while order priority sits at the order level. Mixing grains in one table causes the fan-out above.
4. **Changing it later is expensive.** Moving from order grain to line grain means re-sourcing, rebuilding the fact table, rewriting every downstream model and dashboard, and often reloading history.
5. **Joins stay safe.** You can join two tables safely only if you know both grains. The join is safe at many-to-one, and dangerous at many-to-many or when mixing grains.
6. **It sets storage and cost.** Line grain is about 6M rows and order grain is 1.5M. Finer grain costs more storage and compute but keeps flexibility. Real systems may have billions of lines.

## How to choose it

The standard dimensional-modeling approach (Kimball) is:

1. Pick the business process (here, sales).
2. **Declare the grain** (here, one row per order line item).
3. Then choose dimensions (customer, part, supplier, date).
4. Then choose measures (quantity, price, discount, tax).

The default advice is to **use the finest grain you can**, called atomic grain. In TPCH that's `LINEITEM`. From there you can build coarser aggregates, for example daily revenue per region, as separate tables. Don't build the fact table at an aggregated grain unless there's a strong reason.

## A modeled example

```sql
-- fct_sales: grain = one row per order line item
SELECT
    l.l_orderkey, l.l_linenumber,        -- unique key
    o.o_custkey, l.l_partkey, l.l_suppkey,
    o.o_orderdate, l.l_shipdate,
    l.l_quantity,
    l.l_extendedprice * (1 - l.l_discount) AS net_revenue
FROM lineitem l
JOIN orders o ON o.o_orderkey = l.l_orderkey;
```

Order-level amounts like `O_TOTALPRICE` are left out on purpose. They don't match this grain and would be double-counted.

Write the grain as a comment or doc on every model, and add a uniqueness test on the key (for example, dbt's `unique_combination_of_columns` on `l_orderkey, l_linenumber`). That test enforces the grain in code.
