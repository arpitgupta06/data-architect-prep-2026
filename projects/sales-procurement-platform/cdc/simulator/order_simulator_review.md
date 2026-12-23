# Review of order_simulator.py + Debezium event answers (Dec 23): simulator about 8.5/10

Tested on a throwaway Postgres 16 with this schema (not through Debezium): 2,000 actions gave exactly
2,000 WAL transactions, the action mix matched the weights, and no order was left without lines.

## Strong
- One action = one transaction, so an order and its lines share a transaction id.
- Produces every op type: c, u, and d (plus the tombstone Debezium adds).
- Only valid status moves (placed -> paid -> shipped, or cancelled); picks up `channel` if the column exists.
- Connection settings come from `.env` / PG* variables; no password in the code.

## Fixed after the review (Dec 23)
1. `--seed` was not reproducible: two fresh databases with `--seed 42` differed on 214 of 400 actions.
   Python's rng was seeded, but `order by random()` runs inside Postgres. Added in `__init__`, before the
   information_schema query:

       cur.execute("select setseed(%s)", (rng.random(),))

2. `drop_line` removed lines from finished orders: 57 of 153 deletes hit shipped or cancelled orders. Now:

       select order_id, line_number from sales.order_lines l
       join sales.orders o using (order_id)
       where o.status = 'placed'
         and (select count(*) from sales.order_lines where order_id = l.order_id) > 1
       order by random() limit 1

   With both fixes: two seeded runs were identical, and no line was deleted from a finished order.

## Worth knowing
1. `channel` is checked only at startup: restart the simulator after ALTER TABLE, or new orders keep a null.
2. Run one copy at a time: ids are max(id)+1, so two parallel runs hit a duplicate key. Fix: identity column.
3. Name the columns in the `order_lines` insert, so a schema change can't break it.
4. It logs in as the Postgres admin. A separate app user with only the rights it needs = least privilege.
5. `--rate 0` crashes with a divide-by-zero error.

## Event answers
1. `op: r` = snapshot read of rows that already existed. Correct.
2. before/after: definition right. Order 1003 gives c, u, u; for paid -> shipped, before.status = paid and
   after.status = shipped. The full `before` is there only because of REPLICA IDENTITY FULL; with the
   default it would be null for that update.
3. Tombstone (same key, null value) after each delete: correct. It lets log compaction eventually remove
   every record for that key. Consumers must skip null values.
4. LSN: CORRECTION. It is assigned when the change is WRITTEN to the WAL, not at commit. With overlapping
   transactions, the first to commit can hold the higher LSN. Debezium emits transactions in commit order,
   so LSNs can go backwards between events for different rows. For one row it is safe (row locks), so dbt
   can take the latest event per key by lsn. `updated_at` is set by the app, so it can be wrong or missed.
5. New column: correct (`before` shows channel null for old rows). Follow-up: ADD COLUMN ... DEFAULT 'web'
   makes existing rows read as 'web' in Postgres, but sends no change events. The warehouse needs a
   backfill or a new snapshot.

## Carry into dbt (Dec 24)
- An order and its lines go to different topics, and Kafka doesn't guarantee order across topics: a line
  can land before its order. Models must tolerate that.
- Latest event per key by lsn; handle op = d; skip tombstones.

## Still to answer
Transaction A updates order 1 and stays open. B updates order 2 and commits, then A commits.
Which event reaches Kafka first, and which has the lower LSN?
