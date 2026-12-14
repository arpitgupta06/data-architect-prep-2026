# Review of rbac_masking.sql (Dec 14): about 8/10

## Strong
- Access roles (privileges) vs functional roles (teams); users get functional roles only; roll-up to SYSADMIN.
- FUTURE grants on RAW and MARTS, so dbt-rebuilt tables stay readable.
- IS_ROLE_IN_SESSION instead of CURRENT_ROLE: works through the hierarchy and with secondary roles.
- Policy in its own GOVERNANCE schema; proof queries include negative tests (sales blocked from RAW,
  finance can't DELETE) and POLICY_REFERENCES.
- You spotted that SYSADMIN inherits FR_FINANCE and therefore sees real balances.

## Fix
1. The mask never hides anything from anyone. It's only on RAW, and only finance can read RAW.
   dim_customer doesn't carry c_acctbal. Put the balance where non-finance roles read it (e.g. a
   MARTS model or view with c_acctbal) and mask it there; then d4 proves something.
2. dbt drops column policies. `create or replace table` builds a new table: grants can come back via
   FUTURE grants / copy_grants, masking attachments do not. Re-attach in a dbt post-hook:
     post_hook: "alter table {{ this }} modify column c_acctbal set masking policy revision.governance.mask_acctbal"
   (or tag-based masking: policy on a tag, tag on the column in the post-hook).
3. Re-running the script fails: CREATE OR REPLACE MASKING POLICY errors while the policy is attached.
   Use CREATE MASKING POLICY IF NOT EXISTS + ALTER MASKING POLICY ... SET BODY -> ... for changes.
4. Warehouse name: setup created WH_REVISION; this script uses revision_wh. Check which exists.

## Architect-level improvements
5. Policies should check an ACCESS role, not a team: create AR_PII_ACCTBAL_UNMASK, grant it to FR_FINANCE,
   test IS_ROLE_IN_SESSION('AR_PII_ACCTBAL_UNMASK'). A new team that needs balances = one GRANT, no policy change.
6. Admins seeing PII should be a decision, not a side effect. Remove the ACCOUNTADMIN clause; to keep
   SYSADMIN out, grant the unmask role to finance users directly instead of through the SYSADMIN roll-up.
7. Separation of duties: a governance role owns policies (CREATE MASKING POLICY, APPLY MASKING POLICY);
   object owners (SYSADMIN, dbt) can't remove masks on their own.
8. Missing: the role dbt runs as. Add a transformer role (AR_REVISION_*_RW: create on STAGING/SNAPSHOTS/MARTS,
   read on RAW) so dbt isn't SYSADMIN. Least privilege, same idea as Week 3 IAM.
9. Small: USERADMIN creates roles/users, SECURITYADMIN manages grants (Snowflake's recommended split).
   Masked NULL is indistinguishable from a real NULL in reports; document it, or mask to a band instead.
10. Grants as code in dbt: `+grants: {select: ['ar_revision_marts_r']}` in dbt_project.yml.

---

# Re-review (Dec 14, after fixes): about 9.5/10

All 4 fixes and architect points 5-9 done: mask on MARTS.CUSTOMER_BALANCE with a dbt post-hook,
re-runnable policy, WH_REVISION, policy checks AR_PII_ACCTBAL_UNMASK, no admin clause, FR_FINANCE not
rolled up, GOVERNANCE_ADMIN owns the policy, TR_DBT least privilege, USERADMIN/SECURITYADMIN split,
tag-based option documented, proofs include "even the table owner is masked" and "TR_DBT can't alter the policy".

## Before the first dbt run as TR_DBT
1. Ownership migration. Existing tables/views/snapshot were created by SYSADMIN. TR_DBT can't
   create-or-replace or MERGE into objects it doesn't own, and SNAP_CUSTOMER must not be dropped
   (it holds history). One-time, as SYSADMIN:
     grant ownership on all tables in schema revision.snapshots to role tr_dbt copy current grants;
     grant ownership on all tables in schema revision.marts     to role tr_dbt copy current grants;
     grant ownership on all views  in schema revision.staging   to role tr_dbt copy current grants;
   (+ tables in staging if any). Then dbt build as TR_DBT.

## Design consequences to know
2. The mask applies to TR_DBT too (your d5 proves it). So any dbt model built FROM customer_balance
   would bake NULLs into its own table. Rule: masked tables are presentation/leaf models; build other
   models from staging. Granting TR_DBT the unmask role would instead let real values leak into
   unmasked tables.
3. "SYSADMIN can't manage finance-owned objects": in this design functional roles own nothing
   (TR_DBT owns the objects), so the catch mostly disappears. If FR_FINANCE ever must roll up,
   grant AR_PII_ACCTBAL_UNMASK to finance users directly instead.
4. CREATE SCHEMA: dbt lists existing schemas and only issues CREATE SCHEMA for missing ones. TR_DBT has
   USAGE on the pre-created schemas, so it shouldn't need the privilege.
5. Turn the d0 detective check into a dbt singular test (query POLICY_REFERENCES, fail if the mask isn't
   on CUSTOMER_BALANCE.C_ACCTBAL), so dbt build fails if anyone unsets it.
6. Verify decimals: the policy signature is `number` (NUMBER(38,0)) and c_acctbal is NUMBER(12,2).
   Check d1 shows cents (e.g. 711.56). If values come back rounded, declare the policy as number(12,2).
