CREATE OR REPLACE TABLE REVISION.MODEL.DIM_CUSTOMER (
    customer_sk              NUMBER(38,0)  NOT NULL AUTOINCREMENT,
    c_custkey                NUMBER(38,0)  NOT NULL,
    c_name                   VARCHAR(25),                 -- Type 1: overwritten on ALL versions
    c_mktsegment             VARCHAR(10),                 -- Type 2: new version on change
    credit_category          VARCHAR(20),                 -- Type 2: new version on change
    current_credit_category  VARCHAR(20),                 -- Type 6: latest value, copied onto every version
    effective_from           TIMESTAMP_NTZ NOT NULL,
    effective_to             TIMESTAMP_NTZ NOT NULL DEFAULT '9999-12-31'::TIMESTAMP_NTZ,
    is_current               BOOLEAN       NOT NULL DEFAULT TRUE,
    is_deleted               BOOLEAN       NOT NULL DEFAULT FALSE,
    row_hash                 VARCHAR(32)   NOT NULL,      -- Type 2 attributes only
    loaded_at                TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),   -- row inserted at
    updated_at               TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),   -- last close-out, Type 1 or Type 6 change
    CONSTRAINT pk_dim_customer PRIMARY KEY (customer_sk)  -- documentation only, not enforced
);

-- Unknown member: facts with a missing / late-arriving customer join here instead of disappearing
INSERT INTO REVISION.MODEL.DIM_CUSTOMER
    (customer_sk, c_custkey, c_name, c_mktsegment, credit_category,
     current_credit_category, effective_from, effective_to, is_current, is_deleted, row_hash)
SELECT -1, -1, 'Unknown', 'Unknown', 'Unknown', 'Unknown',
       '1900-01-01'::TIMESTAMP_NTZ, '9999-12-31'::TIMESTAMP_NTZ, TRUE, FALSE, MD5('unknown');
