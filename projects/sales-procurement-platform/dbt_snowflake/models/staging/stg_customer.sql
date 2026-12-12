-- Grain: one row per customer (c_custkey)
WITH src AS (
    SELECT
        c_custkey,
        TRIM(c_name)       AS c_name,          -- Type 1: overwrite, NOT in hash
        TRIM(c_mktsegment) AS c_mktsegment,    -- Type 2
        c_acctbal                              -- kept for debugging, not loaded to the dim
    FROM {{ source('revision_raw', 'customer') }}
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
    MD5(TO_JSON(OBJECT_CONSTRUCT_KEEP_NULL(
        'm', c_mktsegment,
        'c', credit_category
    ))) AS row_hash                                -- Type 2 attributes only
FROM derived
