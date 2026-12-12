**Close-out means ending the current version of a row because something about it has changed**. The old row isn't deleted or overwritten with the new values. It's marked as finished, so the history is kept.
In procedure it's step 2a:

```sql
UPDATE REVISION.MODEL.DIM_CUSTOMER d
SET    effective_to = :load_ts,      -- this version ends now
       is_current   = FALSE,         -- no longer the latest
       updated_at   = :load_ts
FROM   REVISION.STAGING.STG_CUSTOMER s
WHERE  d.c_custkey = s.c_custkey                  -- same customer
  AND  d.is_current = TRUE                        -- only the open version
  AND  d.row_hash IS DISTINCT FROM s.row_hash;    -- a Type 2 attribute changed
```

## Before and after
Customer 1 moves from `Standard` to `High risk`:

|Stage|	credit_category|	effective_from|	effective_to|	is_current|
|-----|----------------|------------------|-------------|--------------|
|Before|	Standard|	1900-01-01|	9999-12-31|	TRUE|
|After| close-out|	Standard|	1900-01-01|	6 Dec 10:00|	FALSE|
|After insert (2b)|	High risk|	6 Dec 10:00|	9999-12-31|	TRUE|

## What gets closed
|Case|	Closed?|
|----|---------|
|credit_category or c_mktsegment changed|	Yes|
|Balance changed but stayed in the same category|	No, the hash is the same|
|Only the name changed|	No, it's Type 1 and is overwritten|
|Brand-new customer|	No, there's nothing to close|
|Customer deleted from the source|	No, unless you enable the optional step 2e in procedure|

## Why it runs before the insert
- After the close-out, a changed customer has **no current row**. The insert looks for exactly that (`NOT EXISTS ... is_current`), so it picks up changed and new customers together.
- Both steps use the same `:load_ts`, so the old row ends exactly when the new one begins.
- Both are in one transaction. If the insert fails, the close-out is rolled back, and no customer is left without a current row.