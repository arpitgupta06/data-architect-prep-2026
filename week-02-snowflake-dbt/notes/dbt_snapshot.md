dbt creates and maintains all three columns in the snapshot table, `snap_customer`. [dim_customer.sql](21-nov-31-dec/projects/sales-procurement-platform/dbt_snowflake/models/marts/dim_customer.sql) only reads them.

**What each one holds (with your `check` strategy)**

| Column | Logic |
| --- | --- |
| `dbt_valid_from` | The time of the snapshot run that first saw this version. |
| `dbt_valid_to` | `NULL` while the version is open. It is filled with the run time when the version is closed. |
| `dbt_scd_id` | A hash identifying the version, roughly `md5(c_custkey \|\| '\|' \|\| run_time)`. |

**What happens on each run**

dbt compares each row from `stg_customer` with the **open** snapshot row (`dbt_valid_to is null`) that has the same `c_custkey`:

| Case | What dbt does |
| --- | --- |
| New customer | Inserts a row with `valid_from = now` and `valid_to = NULL`. |
| `row_hash` changed | Sets the old row's `valid_to = now`, and inserts a new row with `valid_from = now`. |
| `row_hash` unchanged | Nothing, even if `c_name` changed. |
| Customer gone from the source | Sets `valid_to = now` and inserts nothing (`hard_deletes='invalidate'`). |

**Example:** customer 1 goes from Standard to High risk.

| scd_id | credit_category | dbt_valid_from | dbt_valid_to |
| --- | --- | --- | --- |
| `a1f…` | Standard | Dec 9 10:00 | Dec 11 09:00 |
| `7c4…` | High risk | Dec 11 09:00 | `NULL` |

The old `valid_to` equals the new `valid_from`, so there is no gap or overlap.

**How the dimension transforms them**
- `dbt_scd_id` becomes `customer_sk`.
- `effective_from` is `1900-01-01` for the first version and `dbt_valid_from` after that.
- `effective_to` is `coalesce(dbt_valid_to, '9999-12-31')`.
- `is_current` is `dbt_valid_to is null`.
- `is_deleted` is true when the latest version has a `dbt_valid_to`.

**Two points interviewers probe**
- **The times are load times, not business times.** If the balance changed on Monday and the snapshot ran on Thursday, `dbt_valid_from` says Thursday. Several changes between two runs collapse into one.
   - **Answer in one line**: "Snapshots record when we observed a change; if the business needs when it happened, I take a source timestamp or CDC, and build the history from that."

- **`dbt_scd_id` is stable but not reproducible.** It is stored once, so rebuilding `dim_customer` keeps the same keys. Dropping and rebuilding the snapshot gives new run times and therefore new keys, and `fct_order_line` would then need a `--full-refresh`.