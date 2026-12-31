## SNOWFLAKE.LOCAL.ACCOUNT_ROOT_BUDGET

- In Snowflake, the account root budget (SNOWFLAKE.LOCAL.ACCOUNT_ROOT_BUDGET) is the built-in, account-level budget that tracks total credit spending across your whole account for one calendar month and sends alerts when forecast spend goes over your limit.

- Activate with CALL snowflake.local.account_root_budget!ACTIVATE();, set a credit cap with SET_SPENDING_LIMIT(...), and configure email alerts via Snowsight or SQL.