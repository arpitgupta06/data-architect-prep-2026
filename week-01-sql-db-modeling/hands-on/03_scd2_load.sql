-- 1. Build a staging view from RAW.CUSTOMER with the derived credit_category and the hash.
--    (DDL auto-commits, so it stays outside any transaction.)

    -- Grain: one row per customer (c_custkey)
CREATE SCHEMA IF NOT EXISTS REVISION.STAGING;

    -- Grain: one row per customer (c_custkey)
CREATE OR REPLACE VIEW REVISION.STAGING.STG_CUSTOMER AS
WITH src AS (
    SELECT
        c_custkey,
        TRIM(c_name)       AS c_name,          -- Type 1: overwrite, NOT in hash
        TRIM(c_mktsegment) AS c_mktsegment,    -- Type 2
        c_acctbal                              -- kept for debugging, not loaded to the dim
    FROM REVISION.RAW.CUSTOMER
),
derived AS (
    SELECT
        *,
        CASE
            WHEN c_acctbal IS NULL THEN 'Unknown'
            WHEN c_acctbal <  0    THEN 'High risk'
            WHEN c_acctbal <  5000 THEN 'Standard'
            ELSE                        'Preferred'
        END AS credit_category
    FROM src
)
SELECT
    c_custkey,
    c_name,
    c_mktsegment,
    c_acctbal,
    credit_category,
    credit_category AS current_credit_category,   -- Type 6: incoming latest value
    MD5(TO_JSON(OBJECT_CONSTRUCT_KEEP_NULL(
        'm', c_mktsegment,
        'c', credit_category
    ))) AS row_hash                                -- Type 2 attributes only
FROM derived;

select * from revision.staging.stg_customer limit 100;

    -- check
        -- Expect 0 rows
select c_custkey, count(*) from revision.staging.stg_customer group by 1 having count(*) > 1;
select * from revision.staging.stg_customer where row_hash is null or credit_category is null;

        -- Distribution of categories
select credit_category, count(*), min(c_acctbal), max(c_acctbal) from revision.staging.stg_customer group by 1 order by 2 desc;


-- 2. The load as ONE stored procedure (replaces the copy-pasted close-out + insert blocks).
--    Run it every time: first load and re-runs are the same code.
--    - One load_ts for the whole load, so closed row's effective_to = new row's effective_from.
--    - One transaction with an explicit ROLLBACK: Snowflake does not roll back automatically
--      when a statement fails inside BEGIN ... COMMIT.
--    - Order matters: close-out -> insert -> Type 1 -> Type 6 (Type 6 needs the new rows to exist).

CREATE OR REPLACE PROCEDURE REVISION.MODEL.LOAD_DIM_CUSTOMER()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
    load_ts    TIMESTAMP_NTZ DEFAULT SYSDATE();   -- UTC
    dup_count  NUMBER DEFAULT 0;
    duplicate_keys EXCEPTION (-20001, 'STG_CUSTOMER has duplicate c_custkey: aborting before touching the dim');
BEGIN
    -- 2-pre. Fail fast on bad input: UPDATE ... FROM with two matching source rows is
    --        nondeterministic and the INSERT would create two current rows.
    SELECT COUNT(*) INTO :dup_count FROM (
        SELECT c_custkey FROM REVISION.STAGING.STG_CUSTOMER
        GROUP BY c_custkey HAVING COUNT(*) > 1
    );
    IF (dup_count > 0) THEN
        RAISE duplicate_keys;
    END IF;

    BEGIN TRANSACTION;

    -- 2a. Close out current rows whose Type 2 hash changed
    UPDATE REVISION.MODEL.DIM_CUSTOMER d
    SET    effective_to = :load_ts,
           is_current   = FALSE,
           updated_at   = :load_ts
    FROM   REVISION.STAGING.STG_CUSTOMER s
    WHERE  d.c_custkey = s.c_custkey
      AND  d.is_current = TRUE
      AND  d.row_hash IS DISTINCT FROM s.row_hash;

    -- 2b. Insert a new version for each changed customer, plus brand-new customers.
    --     After the close-out, a customer has no current row in exactly two cases:
    --     its hash changed, or it is new. One NOT EXISTS covers both.
    INSERT INTO REVISION.MODEL.DIM_CUSTOMER
        (c_custkey, c_name, c_mktsegment, credit_category, current_credit_category,
         effective_from, effective_to, is_current, is_deleted, row_hash, loaded_at, updated_at)
    SELECT
        s.c_custkey,
        s.c_name,
        s.c_mktsegment,
        s.credit_category,
        s.current_credit_category,
        -- changed customer: new version starts exactly when the old one ended
        -- brand-new customer: valid from the beginning of time (see ADR note below)
        IFF(h.c_custkey IS NOT NULL, :load_ts, '1900-01-01'::TIMESTAMP_NTZ),
        '9999-12-31'::TIMESTAMP_NTZ,
        TRUE,
        FALSE,
        s.row_hash,
        :load_ts,
        :load_ts
    FROM REVISION.STAGING.STG_CUSTOMER s
    LEFT JOIN (SELECT DISTINCT c_custkey FROM REVISION.MODEL.DIM_CUSTOMER) h
           ON h.c_custkey = s.c_custkey          -- has any earlier version
    WHERE NOT EXISTS (
        SELECT 1
        FROM REVISION.MODEL.DIM_CUSTOMER d
        WHERE d.c_custkey = s.c_custkey
          AND d.is_current = TRUE                -- unchanged customers still have one, so are skipped
    );

    -- 2c. Type 1: overwrite c_name on ALL versions (a rename is a correction, no new version)
    UPDATE REVISION.MODEL.DIM_CUSTOMER d
    SET    c_name = s.c_name,
           updated_at = :load_ts
    FROM   REVISION.STAGING.STG_CUSTOMER s
    WHERE  d.c_custkey = s.c_custkey
      AND  d.c_name IS DISTINCT FROM s.c_name;

    -- 2d. Type 6: every version carries today's credit category
    UPDATE REVISION.MODEL.DIM_CUSTOMER d
    SET    current_credit_category = s.credit_category,
           updated_at = :load_ts
    FROM   REVISION.STAGING.STG_CUSTOMER s
    WHERE  d.c_custkey = s.c_custkey
      AND  d.current_credit_category IS DISTINCT FROM s.credit_category;

    -- 2e. OPTIONAL, decide first (ADR): customers deleted in the source.
    --     Closing the row leaves the customer with ZERO is_current rows, so the
    --     "exactly one current row" test below must exclude customers whose latest
    --     version is_deleted (or insert a tombstone version instead of closing).
    -- UPDATE REVISION.MODEL.DIM_CUSTOMER d
    -- SET    effective_to = :load_ts, is_current = FALSE, is_deleted = TRUE
    -- WHERE  d.is_current AND d.c_custkey <> -1
    --   AND  NOT EXISTS (SELECT 1 FROM REVISION.STAGING.STG_CUSTOMER s WHERE s.c_custkey = d.c_custkey);

    COMMIT;
    RETURN 'ok';
EXCEPTION
    WHEN duplicate_keys THEN
        RAISE;                       -- raised before BEGIN TRANSACTION, nothing to roll back
    WHEN OTHER THEN
        ROLLBACK;
        RAISE;
END;
$$;

-- Operations: this procedure must have ONE caller (Airflow / a Snowflake task). Two overlapping runs
-- could both pass the NOT EXISTS and insert the same new version (INSERTs don't block each other).

-- Notes for the ADR:
--   * effective_from for a first version is 1900-01-01: late-arriving orders still find a version,
--     but it claims the customer existed since 1900. Alternative: load_ts + the -1 unknown member.
--   * effective_from is LOAD time, not the business time the category really changed.
--     It answers "what did we know, and when?".

-- 3. Baseline load
CALL REVISION.MODEL.LOAD_DIM_CUSTOMER();

select * from revision.model.dim_customer limit 100;

    -- Exactly one current row per customer (expect 0 rows; the -1 row is also current)
select c_custkey, count_if(is_current) as current_rows
from revision.model.dim_customer
group by 1 having count_if(is_current) <> 1;

    -- No duplicate versions (expect 0 rows)
select c_custkey, effective_from, count(*)
from revision.model.dim_customer
group by 1, 2 having count(*) > 1;

    -- No gaps or overlaps between versions (expect 0 rows)
select *
from (
    select
        c_custkey, effective_to,
        lead(effective_from) over (partition by c_custkey order by effective_from) as next_from
    from revision.model.dim_customer
)
where next_from is not null and effective_to <> next_from;


-- 4. Simulate changes with a few UPDATEs to C_ACCTBAL in RAW, re-run the load, and query one customer's history.

    -- Look before changing (values for these 3 customers)
select c_custkey, c_acctbal, c_mktsegment from revision.raw.customer
where c_custkey in (1,2,3);

    --  source changes in RAW
update revision.raw.customer set c_acctbal = -250.00 where c_custkey = 1; -- crosses into 'High risk'
update revision.raw.customer set c_acctbal = 9500.00 where c_custkey = 2; -- crosses into 'Preferred'
update revision.raw.customer set c_acctbal = 5000.00 where c_custkey = 3; -- control: only valid if customer 3 was already 'Preferred' (>= 5000)

    -- Customers 1 and 2 should get a new version. Customer 3's balance changes, but its category and hash don't, so it should get no new version. That is the control case that proves the hash works.

    -- Re-run: same procedure, new timestamp
CALL REVISION.MODEL.LOAD_DIM_CUSTOMER();

    -- History of customer 1: expect 2 rows, contiguous;
    -- current_credit_category = 'High risk' on BOTH rows (Type 6), credit_category differs
select customer_sk, c_custkey, credit_category, current_credit_category, effective_from, effective_to, is_current
from REVISION.MODEL.DIM_CUSTOMER
where c_custkey = 1
order by effective_from;

    -- Control: customers 1 and 2 -> 2 versions, customer 3 -> 1 version
SELECT c_custkey, COUNT(*) AS versions
FROM REVISION.MODEL.DIM_CUSTOMER
WHERE c_custkey IN (1, 2, 3)
GROUP BY 1 ORDER BY 1;

    -- Point-in-time lookup: which version applies on a given timestamp?
    -- (half-open interval: >= from AND < to, never BETWEEN)
select customer_sk, credit_category
from revision.model.dim_customer
where c_custkey = 1
    and timestamp '2026-01-15 00:00:00' >= effective_from
    and timestamp '2026-01-15 00:00:00' < effective_to;     -- old version (Standard)

    -- Type 1 check: rename in RAW, re-run, name must change on ALL versions with no new version
update revision.raw.customer set c_name = 'Customer#RENAMED' where c_custkey = 1;
CALL REVISION.MODEL.LOAD_DIM_CUSTOMER();
select customer_sk, c_name, credit_category, effective_from, is_current
from revision.model.dim_customer where c_custkey = 1 order by effective_from;
