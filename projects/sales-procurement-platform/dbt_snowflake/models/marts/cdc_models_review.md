# Review of the CDC models and tests (Dec 31): models 9.5/10, answers 9/10

Files: stg_cdc_customers, stg_cdc_order_lines, cdc_customers_current, cdc_order_lines_current, 4 tests, 2 schema.yml files.

## Checked on a small Snowflake emulator (not on the real account yet)
- An older event that arrives late does not overwrite a newer balance or quantity.
- A late insert does not bring a deleted customer or line back.
- Two lines of one order stay two rows (the two-column key works).
- Each order lines test fails when I break the data on purpose, so the tests can catch something.
- Not checked: the masking post-hook. The emulator run left it out, so check it in Snowflake (below).

## What is good
- Strict casts: a bad number fails the run instead of becoming a quiet NULL.
- discount is number(4,2), the same as Postgres.
- valid_amounts checks live lines only. Duplicate offsets warn, because the marts tolerate them.
- FORCE on the masking post-hook is right: an incremental table is not recreated, so it still has the policy.
  Snowflake's docs: replace with FORCE in one statement, or UNSET then SET, which leaves the column open in between.
- Masking in the mart, not in staging: only TR_DBT reads STAGING, and a mask there would load NULLs.

## Fixed: a flaw in the pattern Claude gave
Staging is a live view. If files load between the model run and the test, matches_events reports good rows as
wrong. All three matches_events tests now compare only events up to the table's own max(loaded_at).

## To know
1. "Same lsn means every column matches" is true only while the staging SQL stays the same. If you fix a cast or
   add a column, old rows keep the old value and the test still passes. After such a change:
   `dbt build --full-refresh --select <model>`. The post-hook puts the mask back.
2. A deleted customer keeps name and account_bal in the mart. For a privacy erasure request, is_deleted is not
   enough: keep the key, lsn and is_deleted, and blank the personal columns. RAW_CDC and S3 hold copies too.
3. Nothing checks that a line has its order, or an order its customer. They arrive through different topics.

## Answers
1. Keep deleted rows: correct. The kept row holds the delete's lsn, so the guard can reject older events.
2. Removing the final where: correct. Add: the damage usually stays until a full refresh, because the newer
   event falls out of the 1-hour window and is not read again.
3. loaded_at: right choice, one correction. "Any new event is newer than the watermark" is not always true.
   loaded_at is when the file's load STARTED, and rows are visible only when it commits. A slow file can start
   at 10:00 and appear at 10:05, after a run that already saw 10:03. The 1-hour lookback exists for this.

## Say it in one line
"I watermark on load time with an overlap, because commit order isn't load-start order, and the merge is
idempotent, so reading events twice is safe."

## Next
- [ ] `dbt build --select stg_cdc_customers+ stg_cdc_order_lines+ stg_cdc_orders+`, then simulator, wait 2 min, build again.
- [ ] Prove the mask: as FR_SALES account_bal is NULL, as FR_FINANCE it is real.
- [ ] Add two relationships tests with severity warn: lines to orders, orders to customers.
- [ ] Add stg_cdc_orders to staging/schema.yml, like the other two.
