# Week 2 · Nov 30-Dec 6 · Snowflake and dbt

Full theory list: see the roadmap doc, Week 2.

## Hands-on checklist
- [ ] Snowpipe load, then bronze -> silver -> gold in dbt
- [ ] Incremental model with late-arriving data + one snapshot
- [ ] Data contracts and tests; trace lineage via manifest.json
- [ ] RBAC for 3 teams with PII masking
- [ ] Fix one spilling/badly pruned query via Query Profile

## Stories to rehearse
- [ ] Sourcing agent: Azure Blob -> Snowflake with approval before destructive steps
- [ ] Snowflake-Webex OAuth2 scope + redirect URI fix
- [ ] dbt lineage tracing via manifest.json (DataTalk)

## Architect question of the week
> Your Snowflake bill doubled in a quarter. How do you find the cause and cut it by 40%?

Write your answer in `architect-question.md`.

## Chain-risk-copilot this week
Load into Snowflake, build dbt layers, tests, snapshots, RBAC.
