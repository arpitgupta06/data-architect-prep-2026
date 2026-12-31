# Interview Q: What is a tombstone, and what do you do if Snowpipe misses data?

## Summary (2 lines)

A tombstone is a Kafka message with a key and a null value that Debezium emits after each delete event, so a compacted topic can drop the key. We filter it out in the S3 sink because it carries nothing to load. Snowpipe can silently miss files (notification never sent, or a failed file under the default `SKIP_FILE`), so you reconcile S3 against `COPY_HISTORY`, repair with `REFRESH`, and make reloads harmless by deduplicating on `kafka_offset`.

## Tombstone

- After an `op: d` event, Debezium writes a second message: same key, value null. Log compaction removes a key once its latest message is null.
- Nothing to load, so `s3-landing.json` drops it (`Filter` transform with `RecordIsTombstone`). The delete itself is the `d` event before it.
- Side effect: each tombstone burns one Kafka offset that never reaches S3. In `03_checks.sql` check 5, a gap of 2 after a `d` is expected; any other gap is a missing event.
- To keep tombstones out at the source instead: `tombstones.on.delete=false` on the Debezium connector.

## Where data can go missing, and how to see it

| Hop | Cause | Detect |
|---|---|---|
| Kafka -> S3 | sink down or lagging | offset gaps in RAW (`03_checks.sql` check 5); fix within Kafka's 7-day retention |
| S3 -> Snowflake | file never announced (notification lost, or file landed before the notification existed) | `04_reconcile.sql` section 3: file in the stage, not in `COPY_HISTORY` as Loaded |
| S3 -> Snowflake | file failed, skipped silently (default `ON_ERROR = SKIP_FILE`); pipe still looks healthy | section 4: status not Loaded, `first_error_message` |
| Row level | partial loads, duplicates | sections 5 and 6; `03_checks.sql` check 4 against Postgres |

## Repair

- Never announced: `ALTER PIPE <pipe> REFRESH`. Already-loaded files are skipped, so no duplicates. Covers files from the last 7 days only.
- Failed: fix the cause from the error message, then refresh. If the pipe doesn't pick the file up, load that path with a manual `COPY INTO`. (Not yet tested here: try one file first.)
- Older than 7 days: manual `COPY INTO ... PATTERN`. A pipe and a manual COPY keep separate load histories, so only copy files section 3 lists as missing or they load twice.

## The safety net

Make reloads harmless: RAW is append-only and each row has `kafka_offset`, `file_name`, `file_row`. dbt staging dedupes on topic + `kafka_offset` and picks the latest event per key by `source.lsn`.

## Windows to remember

Kafka 7 days (default) < REFRESH 7 days < Snowpipe load history 14 days < S3 `cdc/` 30 days (lifecycle rule). The shortest is the deadline for noticing a gap. After the S3 files expire, they are the only replay source gone.

## Correction

LSN is the WAL write position, not commit order, so it is not a strict global commit order. Latest-per-key by `source.lsn` (tie-break `kafka_offset`) is still safe, because changes to one row are written to the WAL in order. Check 4 doesn't depend on Snowpipe's load order for the same reason.
