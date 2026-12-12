-- Grain: one row per customer VERSION (customer_sk), plus the -1 unknown member.
with versions as (
    select * from {{ ref('snap_customer') }}
),

current_stg as (
    -- The snapshot only re-writes a row when row_hash changes, so a pure rename
    -- never reaches it. The live name therefore comes from staging.
    select c_custkey, c_name from {{ ref('stg_customer') }}
),

enriched as (
    select
        v.dbt_scd_id                                                  as customer_sk,
        v.c_custkey,

        -- Type 1: current name on every version. Window = name on the latest snapshot
        -- version; staging wins when it has the customer (see comment above).
        coalesce(
            s.c_name,
            first_value(v.c_name) over (
                partition by v.c_custkey order by v.dbt_valid_from desc
            )
        )                                                             as c_name,

        v.c_mktsegment,                                               -- Type 2
        v.credit_category,                                            -- Type 2

        -- Type 6: today's category on every version (credit_category is in the hash,
        -- so the latest snapshot version always has the current value).
        first_value(v.credit_category) over (
            partition by v.c_custkey order by v.dbt_valid_from desc
        )                                                             as current_credit_category,

        -- first version starts at the beginning of time so late-arriving facts still match
        case
            when row_number() over (
                partition by v.c_custkey order by v.dbt_valid_from
            ) = 1
            then '1900-01-01'::timestamp_ntz
            else v.dbt_valid_from::timestamp_ntz
        end                                                           as effective_from,

        coalesce(v.dbt_valid_to::timestamp_ntz, '9999-12-31'::timestamp_ntz) as effective_to,
        v.dbt_valid_to is null                                        as is_current,

        -- hard_deletes='invalidate' closes the last version and adds no new one, so a
        -- customer whose LATEST version is closed has been deleted in the source.
        (v.dbt_valid_to is not null
         and row_number() over (
             partition by v.c_custkey order by v.dbt_valid_from desc
         ) = 1)                                                       as is_deleted,
        v.row_hash
    from versions v
    left join current_stg s
        on s.c_custkey = v.c_custkey
),

unknown_member as (
    select
        '-1'                          as customer_sk,
        -1                            as c_custkey,
        'Unknown'                     as c_name,
        'Unknown'                     as c_mktsegment,
        'Unknown'                     as credit_category,
        'Unknown'                     as current_credit_category,
        '1900-01-01'::timestamp_ntz   as effective_from,
        '9999-12-31'::timestamp_ntz   as effective_to,
        true                          as is_current,
        false                         as is_deleted,
        md5('unknown')                as row_hash
)

select * from enriched
union all
select * from unknown_member
