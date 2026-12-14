-- Grain: one row per customer (c_custkey), current balance.
-- Exists so sales/procurement can read customer attributes WITHOUT the balance:
-- c_acctbal is masked by REVISION.GOVERNANCE.MASK_ACCTBAL (real value only for AR_PII_ACCTBAL_UNMASK).
-- dbt rebuilds this table with create or replace, which drops column policies, so the
-- post-hook re-attaches it on every build. If the hook fails the build fails (no silent unmasked table).
{{ config(
    materialized='table',
    post_hook="alter table {{ this }} modify column c_acctbal set masking policy revision.governance.mask_acctbal"
) }}

select
    c_custkey,
    c_name,
    c_mktsegment,
    credit_category,
    c_acctbal
from {{ ref('stg_customer') }}
