{% snapshot snap_customer %}
{{
  config(
    target_database='REVISION',
    target_schema='snapshots',
    unique_key='c_custkey',
    strategy='check',
    check_cols=['row_hash'],
    hard_deletes='invalidate'
  )
}}

-- hard_deletes='invalidate': a customer gone from the source gets its open version closed
-- (dbt_valid_to set, no new row), so it has ZERO current rows; dim_customer flags is_deleted.

-- row_hash covers the Type 2 attributes only (c_mktsegment, credit_category),
-- so a rename or a balance move inside the same credit band does NOT open a new version.
-- Explicit columns on purpose: c_acctbal and any derived "current" value would be frozen
-- per version. c_name is stored as of the version's creation; dim_customer overrides it.
select
    c_custkey,
    c_name,
    c_mktsegment,
    credit_category,
    row_hash
from {{ ref('stg_customer') }}

{% endsnapshot %}
