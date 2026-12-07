# Review of 02_modeling.sql (Dec 4)

1. Join with a half-open interval, not BETWEEN:
     f.order_ts >= d.effective_from AND f.order_ts < d.effective_to
   BETWEEN is inclusive at both ends, so on a change boundary two versions match -> fan-out.
2. Hashing: CONCAT with a NULL returns NULL in Snowflake, so the hash isn't NULL-safe by itself.
   Use e.g. MD5(TO_JSON(OBJECT_CONSTRUCT_KEEP_NULL('n',c_name,'m',c_mktsegment,'c',credit_category)))
   or COALESCE each column + a delimiter ('ab'||'c' = 'a'||'bc' without one).
3. Decide SCD type per attribute: c_name is usually a correction -> Type 1 (overwrite all versions);
   c_mktsegment, credit_category -> Type 2. Keep c_name out of row_hash if it's Type 1.
4. Snowflake does NOT enforce PRIMARY KEY / UNIQUE (only NOT NULL). Test uniqueness yourself
   (dbt unique test, or a GROUP BY ... HAVING COUNT(*) > 1 check). Also test: one is_current per c_custkey.
5. Add an "unknown" member row (customer_sk = -1) so facts with a missing/late customer still join.
6. Optional extras: current_credit_category (Type 6), is_deleted (source deletes), batch_id.
