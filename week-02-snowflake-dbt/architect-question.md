# Your Snowflake bill doubled in a quarter. How do you find the cause and cut it by 40%?


# why can two warehouses query the same table at the same time without slowing each other down?
Snowflake separates storage from compute: the table's data sits once in shared cloud storage, and each warehouse is its own independent compute cluster with its own CPU, memory and local cache. Since warehouses don't share compute resources and reads don't lock the data (micro-partitions are immutable), two warehouses can read the same table at the same time without contending for anything.


Use templates/system-design.md structure.
