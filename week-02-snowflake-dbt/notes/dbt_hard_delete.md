# hard_deletes='invalidate'

In dbt snapshots, setting `hard_deletes='invalidate'` tells dbt to close out a historical record in your snapshot table when that row is permanently deleted from the source database.

## How It Works Step-by-Step
When a source system performs a "hard delete" (using a SQL DELETE statement rather than a soft-delete flag), the row simply vanishes from the source table.
1. Detection. During a snapshot run, dbt compares the unique keys in your source table against the active rows (dbt_valid_to IS NULL) in your snapshot table.
2. Invalidation. If a key is missing from the source, dbt recognizes it was deleted and updates its dbt_valid_to column to the current snapshot timestamp.
3. Result. The record stays in your snapshot table for historical auditing, but queries filtering for WHERE dbt_valid_to IS NULL will no longer treat it as an active record.

## Example Walkthrough

Suppose you are snapshotting an orders table:

**Day 1**: Order #101 is created in the source database.

```sql
order_id	status	dbt_valid_from	dbt_valid_to
101	pending	2026-01-01 08:00:00	NULL
```

**Day 2**: Order #101 is completely deleted (DELETE FROM orders WHERE order_id = 101) from the source database, and your dbt snapshot runs at 08:00:00.

```sql
order_id	status	dbt_valid_from	dbt_valid_to
101	pending	2026-01-01 08:00:00	2026-01-02 08:00:00
```