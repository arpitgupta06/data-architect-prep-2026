# week-02-snowflake-dbt session log

Summary of this week's sessions with Claude: questions asked, your answers, suggestions and decisions.

## Dec 5 (Sat): Week 2 start

- Starting 5 days late (Week 1 ran long). Re-baseline of the remaining calendar proposed; awaiting your OK.
- Day 1 plan: dbt project for the sales & procurement platform at
  `projects/sales-procurement-platform/dbt/`, profiles.yml outside the repo (~/.dbt), sources on
  REVISION.RAW, staging models, then a dbt snapshot that reproduces the hand-written SCD2 load.
- Questions set: snapshot strategy (timestamp vs check), dbt_valid_from/to mapping, what the snapshot does
  NOT do that LOAD_DIM_CUSTOMER does; theory: Snowflake's three layers.

## Dec 7 (Mon): calendar re-baselined

Approved and applied to the roadmap doc, diagram, week READMEs, main README and progress tracker:
W2 Dec 6-12, W3 Dec 13-19, W4 Dec 20-24 (shortened), W5 Dec 25-29, W6 Dec 30-31 + mocks Jan 1-7.
