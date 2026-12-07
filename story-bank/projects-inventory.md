# Project inventory

Chain-Risk-Copilot is parked (not complete); kept out of the inventory and pitch until finished.

Scale numbers are as stated (Nov 21). Outcome numbers are left open until they can be measured or
honestly estimated: see "Outcome evidence" below each project. Never put a number on the CV
that you can't explain how you got.

| Project | Problem it solves | Stack | Scale | Team | Outcome (evidence-based) |
| --- | --- | --- | --- | --- | --- |
| DataTalk | Non-technical users ask the warehouse questions in plain English and get plain-English answers, no SQL | LangChain/LangGraph, RAG, Kafka, Postgres, dbt | ~1 GB/day, 4-5 sources, ~50 users | 7-9 | Ticket to tech team, resolved within a 24-hour SLA -> self-serve answer in chat (confirm typical answer time) |
| DQF (Data Quality Factory) | SAP data into Snowflake; 4 Snowflake Cortex AI agents load raw -> staging, diagnose against the data dictionary, remediate, publish to gold | Snowflake, Cortex AI, SAP source | ~1 GB/day, 10-15 stakeholders | ~9 | Remediation run ~10 min (stored procedures) -> ~3-4 min (Cortex agents), roughly 60-70% faster |

## Outcome evidence to collect

### DataTalk
- [ ] Before: how did users get answers (ticket to analyst?) and how long did it take?
- [ ] Volume: questions asked per week/month
- [ ] Accuracy: % correct on an eval set (Week 5 builds this: 30 questions)
- [ ] Latency: typical seconds per answer


### DQF
- [ ] Before: people x days spent on data quality per load cycle
- [ ] Rules: number of data-dictionary checks automated
- [ ] Split: % issues auto-remediated vs sent to a human
- [ ] Prevented: issues caught before reaching gold
- [ ] Cost: Cortex credits per run
