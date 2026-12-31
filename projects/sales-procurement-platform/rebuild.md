# Rebuild the REVISION platform in a new Snowflake account

Everything in REVISION is code. This runbook rebuilds it from an empty account in about 30 minutes.
Written Dec 22 for the move from the first trial to a fresh one (trial ends ~Dec 25).

## 0. Before the old account expires

- [ ] Everything committed and pushed to `data-architect-prep-2026` (`git status` clean).
- [ ] Optional: keep the SCD2 history of `SNAPSHOTS.SNAP_CUSTOMER` (it can't be regenerated; it was simulated):
      ```sql
      -- as TR_DBT or SYSADMIN, in the OLD account
      copy into @~/snap_customer/ from revision.snapshots.snap_customer
        file_format = (type = parquet) header = true overwrite = true;
      -- then from SnowSQL: get @~/snap_customer/ file://./backup/
      ```
- [ ] Note the old account identifier; you won't need it again.

## 1. Create the new trial

| Setting | Choose | Why |
| --- | --- | --- |
| Edition | **Enterprise** | Masking policies (column-level security) need Enterprise |
| Cloud | **AWS** | Same cloud as the S3 landing bucket |
| Region | **US East (Northern Virginia), us-east-1** | Same region as the S3 bucket. Mumbai was not offered at sign-up (Dec 24). Avoid Thailand: AWS keeps that region off by default |

Record the account identifier (`<orgname>-<account_name>`) in your password manager, not in the repo.

## 2. Run order

| Step | Run | As role | Creates |
| --- | --- | --- | --- |
| 1 | `week-01-sql-db-modeling/hands-on/00_setup_and_explore.sql` (sections 1-3) | SYSADMIN | WH_REVISION, database REVISION, schemas RAW + MODEL, RAW copies of TPC-H SF1 |
| 2 | `week-02-snowflake-dbt/hands-on/rbac_masking.sql` sections **0, a, b, c** | SYSADMIN / USERADMIN / SECURITYADMIN / GOVERNANCE_ADMIN (the script switches) | Schemas STAGING, SNAPSHOTS, MARTS, GOVERNANCE; all AR_/FR_/TR_ roles; grants; MASK_ACCTBAL |
| 3 | Update `~/.dbt/profiles.yml` (see section 3) | - | dbt points at the new account as TR_DBT |
| 4 | `dbt debug` then `dbt build` in `projects/sales-procurement-platform/dbt_snowflake` | TR_DBT | STG_* views, SNAP_CUSTOMER, DIM_CUSTOMER, FCT_ORDER_LINE, CUSTOMER_BALANCE (+ mask via post-hook), all tests |
| 5 | `rbac_masking.sql` section **d** (proofs) | each FR_ role | Evidence: finance sees balances, sales/procurement/SYSADMIN/TR_DBT see NULL |
| 6 | Re-create SCD2 history (section 4) | SYSADMIN, then dbt | A second version for customers 1 and 2 |
| 7 | Optional legacy: `02_modeling.sql`, `03_scd2_load.sql` | SYSADMIN | MODEL.DIM_CUSTOMER + LOAD_DIM_CUSTOMER (Week 1 reference only) |

**No ownership transfer is needed this time.** In the old account dbt first ran as SYSADMIN, so its objects
had to be handed to TR_DBT. In a fresh account dbt runs as TR_DBT from the first build, so TR_DBT owns
everything it creates. (RAW stays owned by SYSADMIN, which is intended.)

## 3. profiles.yml (outside the repo, in `~/.dbt/`)

```yaml
dbt_snowflake:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <orgname>-<account_name>      # new account identifier
      user: <your_user>
      authenticator: snowflake_jwt            # key-pair auth; or 'externalbrowser' while learning
      private_key_path: ~/.ssh/snowflake_rsa_key.p8
      role: TR_DBT
      warehouse: WH_REVISION
      database: REVISION
      schema: MARTS                           # custom schemas come from dbt_project.yml (+schema)
      threads: 4
```

Never commit this file. Prefer key-pair auth over a password: it is what a service account would use.

## 4. Re-create SCD2 history (so the snapshot has more than one version)

```sql
use role sysadmin;
update revision.raw.customer set c_acctbal = -250.00 where c_custkey = 1;  -- Standard -> High risk
update revision.raw.customer set c_acctbal = 9500.00 where c_custkey = 2;  -- Standard -> Preferred
update revision.raw.customer set c_acctbal = 5000.00 where c_custkey = 3;  -- control: stays Preferred
```
Then `dbt build` again. Check: customers 1 and 2 have 2 versions, customer 3 has 1.

## 5. Verify the rebuild (all must pass)

- [x] `dbt build`: 0 errors (the unknown-customer test may warn only if late-arriving rows exist)
- [x] `select count(*) from revision.marts.fct_order_line` = `select count(*) from revision.raw.lineitem` (~6,001,215)
- [ ] POLICY_REFERENCES lists CUSTOMER_BALANCE.C_ACCTBAL
- [ ] FR_FINANCE sees real c_acctbal with cents; FR_SALES sees NULL
- [ ] `show grants of role ar_pii_acctbal_unmask` -> FR_FINANCE only

## 6. After the rebuild (Week 3, Dec 24)

- Create the Snowflake -> S3 storage integration in the NEW account (its IAM user ARN and external ID are
  generated per integration, so the IAM trust policy is finished only after this step).
- Snowpipe + CDC landing follow from there.

## Interview line

"I rebuilt the whole platform in a fresh account from code: setup, RBAC, then dbt build, verified by tests
and a reconciliation check. The only thing that isn't code is history, and that's why snapshots are backed up."
