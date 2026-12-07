SCD Type 6 (Hybrid SCD) is a data warehousing technique that combines `Type 1, Type 2, and Type 3 slowly changing dimensions (1 + 2 + 3 = 6)` into a single table. It lets you track a complete history of changes while simultaneously seeing the latest current value on every historical row.

## How It Combines Types 1, 2, and 3
- **Type 2 (New Rows):** When an attribute changes, a new row is inserted with Start_Date, End_Date, and a Current_Flag to preserve the full timeline.
- **Type 3 (Extra Columns):** The table keeps separate columns on the same row to store both the historical value (active during that row's timeframe) and the current value.
- **Type 1 (Overwrite):** Whenever a new change happens, the current value column is overwritten across all historical rows for that entity.

## Example: Tracking a Customer's City
Suppose Customer C101 starts in Delhi, moves to Mumbai in 2024, and moves to Bengaluru in 2026:

|Surrogate_Key|	Customer_ID| Historical_City (Type 2)|	Current_City (Type 1 & 3)|	Start_Date|	End_Date|Is_Current|
|--------------|-----------|-------------------------|---------------------------|------------|---------|----------|
|1	|C101	|Delhi|	Bengaluru|	2022-01-01|	2024-05-31|	N|
|2	|C101	|Mumbai| Bengaluru|	2024-06-01|	2026-02-14|	N|
|3	|C101	|Bengaluru|	Bengaluru|	2026-02-15|	9999-12-31|	Y|
