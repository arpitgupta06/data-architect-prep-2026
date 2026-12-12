-- Same rule as dbt_utils.mutually_exclusive_ranges(gaps: not_allowed):
-- inside one customer, each version must start exactly when the previous one ends.
-- Returns offenders; the test passes when this returns 0 rows.
with ordered as (
    select
        c_custkey,
        effective_from,
        effective_to,
        lag(effective_to) over (partition by c_custkey order by effective_from) as prev_to
    from {{ ref('dim_customer') }}
)
select *
from ordered
where effective_to <= effective_from                       -- empty or inverted range
   or (prev_to is not null and prev_to <> effective_from)  -- overlap (<) or gap (>)
