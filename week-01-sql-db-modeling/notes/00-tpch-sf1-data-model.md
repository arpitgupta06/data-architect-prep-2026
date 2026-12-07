# TPCH_SF1 data model

TPC-H models a **wholesale supplier business**: customers place orders, each order has line items, and each line item is a part supplied by a supplier. It has **8 tables** in a normalized, roughly 3NF schema. That's an OLTP-style layout used to benchmark analytical queries. It isn't a star schema.

Source: `SNOWFLAKE_SAMPLE_DATA.TPCH_SF1`

## Entity relationships

```
REGION (5) ──< NATION (25) ──< CUSTOMER (150K) ──< ORDERS (1.5M) ──< LINEITEM (~6M)
                    │                                                    │   │
                    └──────< SUPPLIER (10K) ──< PARTSUPP (800K) >── PART (200K)
                                                    └────────────────────┘
                                          (LINEITEM → PARTSUPP via partkey+suppkey)
```

Row counts are for SF1, where SF means scale factor, about 1 GB of raw data.

## The tables

| Table | Role | Primary key | Foreign keys | Key columns |
|---|---|---|---|---|
| **REGION** | Geography, top level (5 rows) | R_REGIONKEY | none | R_NAME |
| **NATION** | Countries (25 rows) | N_NATIONKEY | N_REGIONKEY → REGION | N_NAME |
| **CUSTOMER** | Buyers | C_CUSTKEY | C_NATIONKEY → NATION | C_NAME, C_ACCTBAL, C_MKTSEGMENT |
| **SUPPLIER** | Sellers | S_SUPPKEY | S_NATIONKEY → NATION | S_NAME, S_ACCTBAL |
| **PART** | Product catalog | P_PARTKEY | none | P_NAME, P_BRAND, P_TYPE, P_SIZE, P_RETAILPRICE |
| **PARTSUPP** | Which supplier sells which part | (PS_PARTKEY, PS_SUPPKEY) | → PART, → SUPPLIER | PS_AVAILQTY, PS_SUPPLYCOST |
| **ORDERS** | Order header | O_ORDERKEY | O_CUSTKEY → CUSTOMER | O_ORDERSTATUS, O_TOTALPRICE, O_ORDERDATE, O_ORDERPRIORITY |
| **LINEITEM** | Order detail, one row per item (the biggest table) | (L_ORDERKEY, L_LINENUMBER) | → ORDERS, → PARTSUPP (L_PARTKEY, L_SUPPKEY) | L_QUANTITY, L_EXTENDEDPRICE, L_DISCOUNT, L_TAX, L_SHIPDATE, L_RETURNFLAG |

## Why it's modeled this way

1. **Geography is split into two levels.** Region and nation are separate tables, so `CUSTOMER` and `SUPPLIER` store only a nation key. This avoids repeating the nation and region names on every row, and it's classic normalization (snowflaking the geography).
2. **PARTSUPP is a bridge table.** Part and supplier are many-to-many: a part can come from several suppliers, and a supplier sells many parts. `PARTSUPP` resolves that, and it holds the attributes that belong to the *pair*, namely supply cost and available quantity.
3. **ORDERS and LINEITEM form a header/detail pair.** `ORDERS` holds order-level facts (customer, date, status, total). `LINEITEM` holds one row per product line (quantity, price, discount, tax, and the ship, commit and receipt dates). Together they act like the fact data, and `LINEITEM` is the true transaction grain.
4. **LINEITEM uses a composite foreign key.** `(L_PARTKEY, L_SUPPKEY)` points to `PARTSUPP`, not to `PART` and `SUPPLIER` separately. This guarantees that a line item references a valid part and supplier combination.
5. **Snowflake has no enforced constraints here.** The sample tables don't enforce PK/FK constraints, so the relationships above are logical. You have to join on those keys yourself.

## Typical join path

```sql
-- Revenue by customer region
SELECT r.r_name, SUM(l.l_extendedprice * (1 - l.l_discount)) AS revenue
FROM lineitem l
JOIN orders   o ON l.l_orderkey  = o.o_orderkey
JOIN customer c ON o.o_custkey   = c.c_custkey
JOIN nation   n ON c.c_nationkey = n.n_nationkey
JOIN region   r ON n.n_regionkey = r.r_regionkey
GROUP BY r.r_name;
```

## If remodeled dimensionally

- **Fact table:** `FCT_SALES` at lineitem grain, with measures such as quantity, extended price, discount, tax and net revenue.
- **Dimensions:**
  - `DIM_CUSTOMER`, with nation and region flattened in.
  - `DIM_SUPPLIER`, with nation and region flattened in.
  - `DIM_PART`.
  - `DIM_DATE`, role-playing as order, ship, commit and receipt date.
  - Order attributes such as status and priority, either as a degenerate or junk dimension or kept in the fact.
- `PARTSUPP` would become its own **inventory/cost fact table** (supply cost and available quantity).

This remodeling is a good dbt or Snowflake exercise: staging models mirror the 8 tables, and marts build the star schema from them.
