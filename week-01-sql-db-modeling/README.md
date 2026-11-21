# Week 1 · Nov 23-29 · SQL, databases and data modeling

Full theory list: see the roadmap doc, Week 1.

## Hands-on checklist
- [ ] 15 SQL problems (sessionization, gaps & islands, top-N, cohorts, dedup)
- [ ] Read EXPLAIN plans for 3 slow Postgres queries and fix them
- [ ] Model blockchain data 3 ways: star, Data Vault, OBT
- [ ] SCD Type 2 by hand with MERGE

## Stories to rehearse
- [ ] SalesOrders/PurchaseOrders LEFT JOIN + CASE bug
- [ ] Choosing fact-table grain on a client project

## Architect question of the week
> Design the data model for a multi-tenant SaaS analytics product. How do you isolate tenants and keep queries fast?

Write your answer in `architect-question.md`.

## Chain-risk-copilot this week
Design the warehouse model for blocks, transactions, wallets, tokens. Decide grain + SCD types.
