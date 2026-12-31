/*
RBAC + masking for REVISION (TPC-H copy: RAW -> STAGING -> SNAPSHOTS -> MARTS). Re-runnable.

Run order
  1. This script, sections 0-c   (roles, grants, policy)
  2. dbt build                   (creates MARTS.CUSTOMER_BALANCE; post-hook attaches the mask)
  3. This script, section d      (proofs)

Roles
  Access roles (AR_*)     privileges on objects / policy outcomes. No people.
  Functional roles (FR_*) a team = a bundle of access roles.
  Service role            TR_DBT: what dbt runs as. Least privilege, not SYSADMIN.
  Governance role         GOVERNANCE_ADMIN: owns the masking policy. Table owners can't alter it.

    AR_REVISION_RAW_R ------------------------------> TR_DBT, FR_FINANCE
    AR_REVISION_MARTS_R ----------------------------> FR_SALES, FR_PROCUREMENT, FR_FINANCE
    AR_REVISION_WH_USE -----------------------------> TR_DBT, FR_SALES, FR_PROCUREMENT, FR_FINANCE
    AR_PII_ACCTBAL_UNMASK (policy checks this) -----> FR_FINANCE only
    FR_SALES, FR_PROCUREMENT, TR_DBT, GOVERNANCE_ADMIN --> SYSADMIN / SECURITYADMIN (managed)
    FR_FINANCE is deliberately NOT rolled up to SYSADMIN, so admins don't inherit the unmask role.

Masking decisions
  * The mask sits on MARTS.CUSTOMER_BALANCE, the table non-finance roles actually read.
  * RAW.CUSTOMER is NOT masked: only finance and dbt can read RAW, and a mask there would make dbt
    load NULLs into the mart. Access to RAW is controlled by the schema grant instead.
  * Masked value is NULL (column is NUMBER). A masked NULL looks like a real NULL: document it.
*/

-- =====================================================================
-- 0) Objects  (SYSADMIN owns databases/schemas/warehouse)
-- =====================================================================
use role sysadmin;
create warehouse if not exists wh_revision warehouse_size = 'XSMALL' auto_suspend = 60 auto_resume = true;
create database  if not exists revision;
create schema if not exists revision.raw;
create schema if not exists revision.staging;
create schema if not exists revision.snapshots;
create schema if not exists revision.marts;
create schema if not exists revision.governance;

-- =====================================================================
-- a) Roles and how they roll up
--    USERADMIN creates roles, SECURITYADMIN grants them (Snowflake's recommended split)
-- =====================================================================
use role useradmin;
create role if not exists ar_revision_raw_r      comment = 'read REVISION.RAW';
create role if not exists ar_revision_marts_r    comment = 'read REVISION.MARTS';
create role if not exists ar_revision_wh_use     comment = 'use WH_REVISION';
create role if not exists ar_pii_acctbal_unmask  comment = 'sees real c_acctbal; checked by MASK_ACCTBAL';
create role if not exists fr_sales               comment = 'sales team';
create role if not exists fr_procurement         comment = 'procurement team';
create role if not exists fr_finance             comment = 'finance team';
create role if not exists tr_dbt                 comment = 'dbt runs as this';
create role if not exists governance_admin       comment = 'owns masking policies';

use role securityadmin;

-- access -> functional / service
grant role ar_revision_marts_r   to role fr_sales;
grant role ar_revision_marts_r   to role fr_procurement;
grant role ar_revision_marts_r   to role fr_finance;
grant role ar_revision_raw_r     to role fr_finance;
grant role ar_revision_raw_r     to role tr_dbt;
grant role ar_revision_wh_use    to role fr_sales;
grant role ar_revision_wh_use    to role fr_procurement;
grant role ar_revision_wh_use    to role fr_finance;
grant role ar_revision_wh_use    to role tr_dbt;
grant role ar_pii_acctbal_unmask to role fr_finance;   -- one GRANT per extra team that may see balances

-- done till 24/12

-- roll-up. NOT fr_finance (see header). Add it only if admins should see balances.
grant role fr_sales          to role sysadmin;
grant role fr_procurement    to role sysadmin;
grant role tr_dbt            to role sysadmin;         -- so SYSADMIN can manage what dbt builds
grant role governance_admin  to role securityadmin;

-- people get functional roles only. Grant yourself the team roles to run section d.
-- Your own login user is usually owned by ACCOUNTADMIN (it created the account), and SECURITYADMIN can't
-- see it: "User '...' does not exist or not authorized". So grant to the user as ACCOUNTADMIN.
-- Check with: show users;  (owner column). Real team members' users, created by USERADMIN, work with SECURITYADMIN.
use role accountadmin;
show users;

select "name", 'login_name' from table(result_scan(last_query_id()))
where "login_name" = current_user() or "name" = current_user();

-- The user object is lowercase (created quoted), so the name must be double-quoted inside the string;
-- unquoted, Snowflake upper-cases it to ARPITPRADEEPGUPTA and says the user doesn't exist.
set me = '"ARPITGUPTA"';
use role accountadmin;
grant role fr_sales      to user identifier($me);
grant role fr_procurement to user identifier($me);
grant role fr_finance     to user identifier($me);
grant role tr_dbt         to user identifier($me);    -- dbt's profile.yml: role: TR_DBT

-- =====================================================================
-- b) Grants on database, schemas, warehouse
-- =====================================================================
use role sysadmin;

grant usage, operate on warehouse wh_revision to role ar_revision_wh_use;

grant usage on database revision to role ar_revision_raw_r;
grant usage on database revision to role ar_revision_marts_r;
grant usage on database revision to role tr_dbt;
grant usage on database revision to role governance_admin;

-- readers: RAW and MARTS (FUTURE grants so dbt's create-or-replace tables stay readable)
grant usage on schema revision.raw to role ar_revision_raw_r;
grant select on all    tables in schema revision.raw to role ar_revision_raw_r;
grant select on future tables in schema revision.raw to role ar_revision_raw_r;
grant select on all    views  in schema revision.raw to role ar_revision_raw_r;
grant select on future views  in schema revision.raw to role ar_revision_raw_r;

grant usage on schema revision.marts to role ar_revision_marts_r;
grant select on all    tables in schema revision.marts to role ar_revision_marts_r;
grant select on future tables in schema revision.marts to role ar_revision_marts_r;
grant select on all    views  in schema revision.marts to role ar_revision_marts_r;
grant select on future views  in schema revision.marts to role ar_revision_marts_r;

-- transformer: create objects in STAGING / SNAPSHOTS / MARTS, nothing else.
-- Schemas are pre-created above, so TR_DBT gets no CREATE SCHEMA on the database. If dbt's
-- "create schema if not exists" still complains, that is the privilege to look at (decide, don't just grant).
grant usage, create table, create view on schema revision.staging   to role tr_dbt;
grant usage, create table, create view on schema revision.snapshots to role tr_dbt;
grant usage, create table, create view on schema revision.marts     to role tr_dbt;
-- (reads RAW through AR_REVISION_RAW_R; no write on RAW)

-- Hand the objects dbt already built (owned by SYSADMIN) to TR_DBT. Without this the first build as
-- TR_DBT fails: it can't replace or MERGE into tables it doesn't own. Do NOT drop and rebuild:
-- SNAP_CUSTOMER holds the SCD2 history and a drop loses it for good.
-- COPY CURRENT GRANTS keeps the existing SELECT grants. Run once; SYSADMIN still reaches the objects
-- afterwards because it inherits TR_DBT.
use role sysadmin;
grant ownership on all tables in schema revision.snapshots to role tr_dbt copy current grants;
grant ownership on all tables in schema revision.marts     to role tr_dbt copy current grants;
grant ownership on all views  in schema revision.staging   to role tr_dbt copy current grants;
-- Check nothing is left behind (expect owner TR_DBT everywhere; also catches any TABLES in STAGING):
show tables in schema revision.snapshots;
show tables in schema revision.marts;
show objects in schema revision.staging;

-- =====================================================================
-- c) Masking policy, owned by GOVERNANCE_ADMIN
-- =====================================================================
use role sysadmin;
grant ownership on schema revision.governance to role governance_admin revoke current grants;

use role governance_admin;

-- IF NOT EXISTS + ALTER ... SET BODY: re-runnable even while the policy is attached
-- (CREATE OR REPLACE errors on an attached policy).
create masking policy if not exists revision.governance.mask_acctbal
  as (val number) returns number ->
  case when is_role_in_session('AR_PII_ACCTBAL_UNMASK') then val else null end;

alter masking policy revision.governance.mask_acctbal set body ->
  case when is_role_in_session('AR_PII_ACCTBAL_UNMASK') then val else null end;
-- No ACCOUNTADMIN / SYSADMIN clause: seeing PII is a grant, not a side effect of being an admin.

-- dbt must RE-ATTACH the policy after every rebuild (post-hook), so it needs APPLY on this one policy.
-- It does not get ownership, so it can't change the policy body or drop the policy.
-- (APPLY also allows UNSET on a column: catch that with the POLICY_REFERENCES check in d0 / a scheduled test.)
grant apply on masking policy revision.governance.mask_acctbal to role tr_dbt;
grant usage on schema revision.governance to role tr_dbt;

/* Tag-based alternative (Enterprise): policy hangs on a TAG, columns carry the tag.
   One policy attachment per tag instead of per column; dbt's post-hook sets the tag instead of the policy:
     create tag if not exists revision.governance.pii_acctbal;
     alter tag revision.governance.pii_acctbal set masking policy revision.governance.mask_acctbal;
     -- post_hook: alter table {{ this }} modify column c_acctbal set tag revision.governance.pii_acctbal = 'x'
   Trade-off: new sensitive columns are covered by tagging them; the attachment is still lost on
   create-or-replace, so the post-hook (or a model-level tag config) is still needed. */

-- =====================================================================
-- STOP: run `dbt build` now (as TR_DBT). MARTS.CUSTOMER_BALANCE must exist before section d.
--   dbt_project / profile: role TR_DBT, warehouse WH_REVISION.
--   Post-hook on the model: alter table {{ this }} modify column c_acctbal set masking policy revision.governance.mask_acctbal
-- =====================================================================

-- =====================================================================
-- d) Proof: each role sees the right thing
-- =====================================================================
use role securityadmin;
show grants to role fr_finance;
show grants of role ar_pii_acctbal_unmask;                -- expect: FR_FINANCE only (not SYSADMIN)

-- d0) the mask is attached (re-run after every dbt build; zero rows = silently unmasked!)
use role governance_admin;
select ref_entity_name, ref_column_name, policy_name
from table(revision.information_schema.policy_references(
  policy_name => 'REVISION.GOVERNANCE.MASK_ACCTBAL'));    -- expect: CUSTOMER_BALANCE / C_ACCTBAL

-- d1) FINANCE: real numbers
use role fr_finance;  use warehouse wh_revision;
select current_role() as role, c_custkey, c_name, c_acctbal
from revision.marts.customer_balance order by c_custkey limit 5;           -- real balances
select current_role() as role, count(c_acctbal) as non_null, sum(c_acctbal) as total
from revision.marts.customer_balance;                                       -- non_null = all rows

-- d2) SALES: same query, balance NULL
use role fr_sales;  use warehouse wh_revision;
select current_role() as role, c_custkey, c_name, c_acctbal
from revision.marts.customer_balance order by c_custkey limit 5;           -- c_acctbal = NULL
select current_role() as role, count(*) as rows_visible, count(c_acctbal) as non_null
from revision.marts.customer_balance;                                       -- rows_visible > 0, non_null = 0

-- d3) PROCUREMENT: same as sales
use role fr_procurement;  use warehouse wh_revision;
select current_role() as role, count(*) as rows_visible, count(c_acctbal) as non_null
from revision.marts.customer_balance;                                       -- non_null = 0

-- d4) SYSADMIN (admin, not finance): masked too
use role sysadmin;  use warehouse wh_revision;
select current_role() as role, count(c_acctbal) as non_null
from revision.marts.customer_balance;                                       -- 0

-- d5) boundaries
use role fr_sales;
select count(*) from revision.raw.customer;                                 -- ERROR: no usage on RAW
use role fr_finance;
delete from revision.marts.customer_balance;                                -- ERROR: insufficient privileges
use role tr_dbt;
select count(*) from revision.raw.customer;                                 -- works (dbt reads RAW)
select count(c_acctbal) from revision.marts.customer_balance;              -- 0: even the table's owner is masked
create table revision.raw.should_fail (x int);                              -- ERROR: no create on RAW
alter masking policy revision.governance.mask_acctbal set body -> val;      -- ERROR: not the policy owner

-- d6) the dbt-drops-the-mask test: rebuild and re-run d0 + d2
--     dbt run -s customer_balance   -> d0 still lists CUSTOMER_BALANCE, d2 still NULL.
--     To see what the hook protects, remove the post_hook, rebuild, and watch d2 return real balances.

use role sysadmin;
