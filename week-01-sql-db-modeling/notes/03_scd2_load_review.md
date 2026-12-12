# Review of 03_scd2_load.sql (Dec 5)

Overall: strong, about 8.5/10. One load timestamp for close-out and insert, hash on Type 2 columns only,
a single NOT EXISTS covering changed + new customers, a control case (customer 3), and tests for
one-current-row and no gaps/overlaps. That is production thinking.

## Bugs (fix these)

1. **Type 1 (c_name) is never applied.** c_name is out of the hash (correct), but nothing updates it,
   so a renamed customer keeps the old name forever. Add a step that overwrites ALL versions:
   ```sql
   UPDATE revision.model.dim_customer d
   SET    c_name = s.c_name
   FROM   revision.staging.stg_customer s
   WHERE  d.c_custkey = s.c_custkey
     AND  d.c_name IS DISTINCT FROM s.c_name;
   ```
2. **Type 6 isn't Type 6 yet.** current_credit_category is only set on the new row; the old version
   keeps 'Standard'. Type 6 means every version carries today's value. Same pattern as above:
   update ALL versions of the customer where current_credit_category IS DISTINCT FROM s.credit_category.
   Check: customer 1's history should show 'High risk' as current_credit_category on BOTH rows.
3. **The first load isn't in a transaction.** If the INSERT fails after the UPDATE, closed customers have
   no current row. Wrap close-out + insert (+ Type 1/6 updates) in BEGIN ... COMMIT every time.
   (CREATE VIEW is DDL and auto-commits, so keep it outside the transaction.)
4. **The DDL file is out of sync.** The INSERT uses current_credit_category and is_deleted, and the tests
   mention a -1 row, but 02_modeling.sql doesn't create those. Put the real DDL (with the unknown
   member insert) in the file. The repo must rebuild from scratch (standards: reproducibility).

## Design points to decide (and write an ADR for)

5. **Deletes.** Customers removed from the source are never closed; is_deleted is always FALSE.
   With a full extract: close the current row and set is_deleted = TRUE where c_custkey is not in staging.
6. **First version starts 1900-01-01, also for customers that appear later.** Defensible (late-arriving
   orders still find a version) but it claims the customer existed since 1900. Alternative: load_ts for
   later arrivals + unknown member for earlier facts. Either is fine; document the choice.
7. **Load time vs business time.** effective_from is when *you loaded* the change, not when the
   category actually changed. That answers "what did we know, when?" Say this explicitly in interviews.

## Small fixes

8. `d.row_hash <> s.row_hash` is NULL-unsafe: if either side is NULL the row is skipped. Use
   `NOT EQUAL_NULL(d.row_hash, s.row_hash)` or `IS DISTINCT FROM`.
9. Line 40 `select * from stg_customer` is unqualified: use REVISION.STAGING.STG_CUSTOMER.
10. Steps 2-3 are copy-pasted for the re-run. Make it one block (or a stored procedure) that you run
    each time. This duplication is exactly what a dbt snapshot removes (Week 2).

## Why it can't be one plain MERGE (the hint)

MERGE acts once per source row, but a changed customer needs TWO actions: close the old row AND insert
a new one. The usual trick: feed MERGE the changed rows twice, once with the real key (to match and
close) and once with a NULL key (never matches, so it inserts). Your two-statement version is clearer.

## STG_CUSTOMER
STG_CUSTOMER puts all the preparation of source data in one place, so the load only has to compare and write.

```
RAW.CUSTOMER  →  STG_CUSTOMER (view)  →  DIM_CUSTOMER
 as received       cleaned + derived        history
```

### What it does for you
- **Defines the logic once**. The TRIMs, the credit_category rules and the row_hash live in the view. Your procedure reads STG_CUSTOMER in the duplicate check, the close-out, the insert, the Type 1 update and the Type 6 update. Without the view you'd repeat the CASE and hash expressions in several of them, and if one copy drifted, hashes would stop matching and you'd get false new versions.
- **Keeps RAW untouched**. RAW stays a copy of the source. If a rule is wrong, you fix the view and reload from the same raw data.
- S**hields the load from source changes**. If the source renames C_ACCTBAL, you change the view, not the procedure.
- **Lets you test the input first**. You can check for duplicate keys, NULL hashes and the category distribution before anything touches the dimension.

To change the "High risk" threshold from `< 0 to < 500`, you edit one line in the view. The next load creates new versions for the affected customers.

### Why a view and not a table
1. It's always current: after you UPDATE RAW, the next load sees the change with no extra refresh step.
2. It stores no data.
3. With 150K rows, recomputing it is cheap.
---

# Re-review (Dec 5, after fixes): 9.5/10

All four bugs fixed: Type 1 on all versions, Type 6 on all versions, one stored procedure with a single
load_ts and explicit ROLLBACK, DDL file rebuilt with Type 6 / is_deleted / unknown member (-1).
Extra credit: correct order of steps (Type 6 after insert), tombstone vs close-out analysis for deletes,
a Type 1 test, ADR notes in the file.

Remaining nice-to-haves (not bugs):
- Fail fast on bad input: at the start of the procedure, if STG_CUSTOMER has duplicate c_custkey,
  RAISE before touching the dim. UPDATE ... FROM with two matching source rows is nondeterministic.
- Add updated_at: Type 1 / Type 6 updates change rows but loaded_at only records the insert.
- Single writer: two concurrent runs could both insert versions. Make the orchestrator (Airflow / a
  Snowflake task) the only caller.
