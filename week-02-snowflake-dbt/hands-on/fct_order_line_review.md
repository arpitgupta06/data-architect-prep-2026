# Review of fct_order_line (Dec 11): about 9/10

Previous dim review items fixed: snapshot selects explicit columns, hard_deletes='invalidate' with
is_deleted in the dim, current-row test updated for deleted customers, o_totalprice dropped from staging.

## Strong
- Grain stated; unique_key = grain; merge; on_schema_change='fail'.
- Point-in-time join with half-open interval; LEFT join + COALESCE to '-1' (no lost lines).
- Tests: grain (catches SCD2 fan-out), relationships to dim_customer, reconciliation to source
  (count, quantity, net amount). The reconciliation test is what a reviewer trusts most.
- Answers a/b/c correct; (a) states the 1900 assumption honestly.

## The gap: late-arriving dimension rows stay at -1 forever
A line loaded with customer_sk = '-1' (customer not in the dim yet) is outside the 3-day lookback on
later runs, so it is never re-keyed even after the customer arrives. Fix: on incremental runs also
reprocess orders whose lines currently point at the unknown member, e.g.
    where o_orderdate >= (... lookback ...)
       or o_orderkey in (select l_orderkey from {{ this }} where customer_sk = '-1')
Then add a monitor: count of fact rows at '-1' should trend to zero.

## Smaller
- `lines` is unfiltered: every incremental run scans all of LINEITEM and lets the join discard it.
  Filter lines to the selected orders (semi-join) so the scan matches the batch.
- MERGE never deletes: a line removed at source stays in the fact. Decide (soft-delete flag, or
  periodic full refresh) and document.
- o_orderdate (DATE) vs effective_from (TIMESTAMP_NTZ): implicit cast works; cast explicitly for clarity.
- The reconciliation test reads all of LINEITEM on every build: fine now, scope it to a window at scale.
