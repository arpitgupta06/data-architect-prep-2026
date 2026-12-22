# Interview Q: Why Debezium (CDC) instead of polling `updated_at > :last_run`?

## Question

Debezium means running Kafka, Kafka Connect and a Postgres replication setup. Why not just run this every few minutes?

```sql
select * from orders where updated_at > :last_run
```

Think of at least three kinds of change this simple query would miss or get wrong.

## Summary (2 lines)

Polling `updated_at` sees only the current state of rows that still exist and have a trustworthy timestamp. It misses hard deletes and intermediate states, and it can permanently skip late-committing rows. Log-based CDC (Debezium) reads the WAL, so it captures every committed change, including deletes, in commit order, at the cost of more infrastructure.

## Answer

**1. Hard deletes are invisible.** A deleted row is no longer in `orders`, so no query can return it. The target keeps the order forever, and revenue, counts and joins are wrong. Polling can only catch soft deletes, and only if the app sets `updated_at` when it flags them.

**2. Intermediate states are lost.** The query returns the row's current state, not its history. Suppose an order goes `placed → paid → shipped` between two runs. You only see `shipped`. This breaks anything that needs the transitions, such as funnel timing, SLA metrics, audit trails and event-driven triggers. Debezium emits every committed change in order.

**3. `updated_at` isn't trustworthy.**
- Bulk updates, backfills, manual SQL fixes and some ORM paths don't touch the column. Those changes are missed permanently.
- Clock skew between app servers means the timestamp isn't monotonic with commit order.
- Triggers that are meant to set it may be missing or disabled.

**4. Long transactions create a gap.** A transaction starts at 10:00:00 and sets `updated_at = 10:00:00`. It commits at 10:00:07. If your poll ran at 10:00:05 with `last_run = 10:00:05`, the row wasn't visible then. On the next poll, `updated_at (10:00:00) < last_run`, so it is skipped forever. Rows commit later than their timestamps, and the query can't see that.

**5. Boundary and tie bugs.**
- `>` drops rows that share the exact `last_run` timestamp.
- `>=` re-reads rows, so you need idempotent upserts.
- Coarse timestamp precision makes both problems more likely.
- If `last_run` is the job's start time rather than the max `updated_at` seen, rows written during the run can slip through.

**6. Schema changes and load.** DDL such as new columns or type changes isn't captured. Every poll scans the table, which needs an index on `updated_at` and adds read load on the primary. Latency is bounded below by the polling interval.

## When polling is the right choice

- The table is small or append-mostly.
- Deletes don't matter or are soft.
- Minutes of latency are fine.
- Nobody needs the change history.

Ways to reduce the gaps:
- Subtract a safety overlap from the watermark (for example, re-read the last 10 minutes) and upsert idempotently.
- Use a DB-maintained `updated_at`.
- Run a periodic full reconciliation to catch deletes.

## Rule of thumb

Use CDC when you need deletes, every intermediate change, low latency, or correctness you can prove. Use polling when "eventually roughly right" is acceptable.
