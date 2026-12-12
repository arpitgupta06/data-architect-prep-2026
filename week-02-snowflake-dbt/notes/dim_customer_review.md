# Review of projects/sales-procurement-platform/dbt_snowflake (Dec 9)

Scope: stg_customer, snap_customer, dim_customer, schema.yml, tests/. Overall about 9/10.

## Strong
- Snapshot = history, dim = presentation: the pattern is implemented cleanly.
- customer_sk = dbt_scd_id: deterministic. dim_customer is a table rebuilt every run; an AUTOINCREMENT
  or ROW_NUMBER key would change on every rebuild and silently break every fact that stores it.
- Type 6 from the latest snapshot version is correct because credit_category is in the hash.
- 1900 start for first versions, COALESCE on dbt_valid_to, is_current derived from dbt_valid_to.
- Custom singular tests replacing dbt_utils on Fusion preview: one current row; no overlap AND no gap.
- .gitignore covers target/, logs/, dbt_packages/.

## Fix
1. Snapshot still uses `select *`. It stores c_acctbal and current_credit_category frozen per version:
   stale history. Select only c_custkey, c_name, c_mktsegment, credit_category, row_hash.
   (current_credit_category in staging is now unused: the dim computes it. Drop it from staging too.)
2. Parity with the hand-built load: no delete handling (is_deleted). Decide: snapshot hard_deletes
   (new_record / invalidate, if your dbt build supports it). Note `invalidate` leaves a customer with
   zero current rows, so dim_customer_one_current_row would need to allow deleted customers.

## Worth knowing / nice-to-have
3. Type 1 comes from staging (live RAW) while versions come from the last snapshot run. Correct with
   `dbt build` (snapshot runs first). If someone runs `dbt run -s dim_customer` alone, the name can be
   newer than the versions. Acceptable; say it in the README.
4. Key is a 32-char string: fine on Snowflake, but facts carry a wider key than an integer. Trade-off:
   stable string key vs compact integer. Good interview point.
5. Turn the two singular tests into generic tests (tests/generic/*.sql with {% test %}) so the next SCD2
   dim (dim_supplier) reuses them with one line of YAML.
6. More tests: accepted_values on credit_category; completeness: current rows = staging rows + 1.
7. dbt Fusion is a preview build (dbt_utils won't load). For the demo repo, consider dbt-core 1.9+ so
   packages work; keep Fusion for experimenting.
8. Not yet done: compare row-by-row with the hand-built REVISION.MODEL.DIM_CUSTOMER (MINUS / EXCEPT both ways).
