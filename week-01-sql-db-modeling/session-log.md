# week-01-sql-db-modeling session log

Summary of this week's sessions with Claude: questions asked, your answers, suggestions and decisions.

## Nov 25 (Wed) · Day 1: grain and star schema

**Q1.** "Total ETH deposited into our exchange per day, by risk level of the source address."
- a) Grain? Your answer: "table". Correct: grain is the business event one row represents:
  **one row per inbound transfer to an exchange deposit address** (tx hash + log index).
- b) Store per day? Your answer: yes, because the question is per day. Correct: **no, store the
  atomic grain** and aggregate in the query (or a derived daily table for speed). Reasons:
  1. You can always roll up, never drill down: per-hour, per-customer and per-source questions need atoms.
  2. Compliance needs evidence: "prove it" means pointing to individual transactions.
  3. Risk levels change; re-scoring needs the individual rows.
  4. Mixed grains in one table cause double counting.
- Lesson: never let today's report decide the grain. The grain is set by the business process.
- Grain sentence template: "One row per <business event>, identified by <natural key>."

## Nov 25 (Wed): project switch

- You: Chain-Risk-Copilot is a roadblock; blockchain concepts still unclear, project not complete.
- Decision: revision hands-on moves to a **sales & procurement platform** (orders, POs, customers,
  vendors, materials, invoices), a domain known from DQF. Data: Snowflake TPC-H sample + a Python
  order simulator into Postgres for streaming weeks.
- Chain-Risk-Copilot: continued on the side; its architecture gets its own revision after Dec 31.
  Removed from pitch and inventory until complete (honesty: no claims for unfinished work).
  Blockchain primer to be written in the Chain-Risk-Copilot project directory.
- Updated: roadmap doc, folder (`projects/sales-procurement-platform/`), week READMEs, pitch v2.

**Q2.** January order, customer "Standard"; moved to "High risk" in March; January report re-run in April.
- a) Your answer: both finance and sales want "High risk". Correction: **it depends on the question.**
  Collections/credit exposure today -> current value ("High risk"). Historical analysis, audit,
  "what was our sales mix by credit category in January", commissions -> value at the time ("Standard").
  Real systems must answer both.
- b) Your answer: single overwritten column gives "High risk"; SCD2 gives both. **Correct on the first
  part (that's SCD Type 1).** On the second: SCD2 gives "as it was" easily via the fact's surrogate key;
  "as it is now" needs either a join through the natural key to the current row, or **Type 6**
  (a `current_credit_category` column on every version row).

## Nov 26 (Thu): use Snowflake sample data

- You: signed up for Snowflake; can we model directly on TPC-H / TPC-DS? Yes.
- Approach: **TPC-H is normalised (3NF, OLTP-style) -> you design the star schema from it.
  TPC-DS is already dimensional -> use it as the answer key to compare against.**
- Setup script: `hands-on/00_setup_and_explore.sql` (XSMALL warehouse, auto-suspend 60 s,
  REVISION.RAW copies of TPC-H SF1, REVISION.MODEL for your star schema).
- SCD2 on TPC-H: data is static, so derive `credit_category` from C_ACCTBAL and simulate changes
  with UPDATEs in RAW, then rebuild the dimension.

## Nov 26 (Thu): review of hands-on/01_granularity_check.sql

- Good: grain tested by comparing COUNT(*) with COUNT(DISTINCT candidate keys), a sound technique.
- Fix: alias `UNIQUE_SUPPLY_ORDERS` actually counts (order, line number) = line items; rename `UNIQUE_LINE_ITEMS`.
- Note: (L_ORDERKEY, L_PARTKEY) may also come out unique in this data, but it's not the business key;
  the natural key is (L_ORDERKEY, L_LINENUMBER). Unique-by-accident vs unique-by-definition.
- Missing: the written grain sentence. Answer: "One row per order line, identified by (L_ORDERKEY, L_LINENUMBER)."
- b) not yet answered: hint query given (SUM of O_TOTALPRICE before and after joining to LINEITEM).

## Nov 26 (Thu): (a) clarification and what (b) teaches

- You meant the 4th candidate to be (L_SUPPKEY, L_ORDERKEY). Test it: one supplier can supply several
  lines of one order, so it's likely NOT unique. Either way it isn't the business key.
- (b) lesson: **fan-out / double counting from mixing grains.** O_TOTALPRICE is an order-level measure;
  copied onto every line it's summed ~4 times (6.0M lines / 1.5M orders = ~4 lines per order).
  Rule: a fact table holds only measures true at its grain.
- Order totals instead: (1) sum line amounts: L_EXTENDEDPRICE * (1 - L_DISCOUNT) * (1 + L_TAX);
  (2) a separate order-header fact (FCT_ORDER) at order grain; (3) header-only charges (e.g. freight)
  are allocated down to lines by a rule (value share, quantity share).
- SAP link: sales header VBAK vs items VBAP: the same header-line problem you've seen in DQF.

## Dec 4 (Fri): Q3(c) SCD2 dim_customer, reviewed

Your DDL + column reasons were strong (surrogate key, natural key, effective_from/to, is_current,
row_hash, loaded_at). Review notes in `hands-on/02_modeling_review.md` (next to your 02_modeling.sql).
Gaps: BETWEEN double-matches at boundaries (use >= from AND < to); CONCAT-based hash isn't NULL-safe;
choose SCD type per attribute (name = Type 1); Snowflake doesn't enforce PK; add unknown member (-1).
Next: write the SCD2 load (expire changed rows + insert new versions) and test it with simulated changes.

## Dec 5 (Sat): review of 03_scd2_load.sql

About 8.5/10. Full notes: `hands-on/03_scd2_load_review.md`.
Bugs: Type 1 name never applied; Type 6 current value only on new row; first load not in a transaction;
DDL file out of sync with the table. Decide + document: deletes, 1900 start for late customers,
load time vs business time. Why not one MERGE: a changed customer needs two actions.
Next: fix bugs 1-4, then Week 2 starts with dbt snapshots (the same load, generated).

## Dec 5 (Sat): re-review, 9.5/10. Week 1 closed.

Bugs 1-4 fixed; load is one stored procedure. Nice-to-haves: fail fast on duplicate staging keys,
updated_at, single writer. Notes appended to `hands-on/03_scd2_load_review.md`.

Week 1 carry-overs (not done): 15 SQL problems, EXPLAIN plans in Postgres, star vs Data Vault vs OBT comparison.
