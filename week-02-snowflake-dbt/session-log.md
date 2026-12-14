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

## Dec 7 (Mon): dbt snapshot questions

- a) `check` strategy with check_cols=['row_hash']: correct. Refinement: select only the columns the
  dim needs (select * also stores c_acctbal, which goes stale because it's not a tracked column).
  In dbt 1.9+, prefer YAML snapshot config; `database`/`schema` replace target_database/target_schema.
- b) Partly: yes, dbt_valid_from/dbt_valid_to replace effective_from/to, and is_current is derived.
  Missed: current row has dbt_valid_to = NULL (not 9999-12-31) unless dbt 1.9+ `dbt_valid_to_current`
  is set; half-open joins must handle NULL. dbt also adds dbt_scd_id (an md5 key, not an integer)
  and dbt_updated_at. dbt_valid_from = snapshot run time (load time), same semantics as load_ts.
- c) Excellent: Type 1 on all versions, Type 6 backfill, fail-fast duplicate check (-> unique test
  + dbt build ordering). Also missing from snapshots: unknown member (-1), 1900 start for first version,
  integer surrogate key. Deletes ARE configurable (hard_deletes in 1.9+, invalidate_hard_deletes before).
- Architect pattern: **snapshot captures history; a dim model on top presents it** (Type 1, Type 6,
  unknown member, valid_to default, surrogate key).
- Next task: models/marts/dim_customer.sql on top of snap_customer + tests
  (unique key, one current row per customer, dbt_utils.mutually_exclusive_ranges).
- Open: Snowflake three-layers theory question.
- That's the standard production setup, and a strong interview answer to "would you use dbt snapshots for SCD2?"
  stg_customer  →  snap_customer        →  dim_customer
(clean source)   (raw history, dbt-run)  (Type 1, Type 6, unknown row,
                                          valid_to default, surrogate key)
                                          
## Dec 9 (Wed): review of dim_customer (dbt)

About 9/10. Notes: `hands-on/dim_customer_review.md`.
Strong: deterministic key via dbt_scd_id (rebuilt tables break autoincrement keys), Type 1/6 logic,
custom tests replacing dbt_utils on Fusion. Fix: snapshot select * (stale c_acctbal/current_credit_category),
delete handling parity. Next: fct_order_line with point-in-time join to dim_customer.

## Dec 11 (Fri): review of fct_order_line

About 9/10. Notes: `hands-on/fct_order_line_review.md`. Answers a/b/c correct.
Gap: late-arriving dimension (lines stuck at '-1' after the customer arrives). Smaller: unfiltered
lines scan, MERGE never deletes, explicit date cast.
Next: fix the -1 re-keying; Saturday: RBAC + masking policy design; Sunday: Week 2 mock.

## Dec 11 (Fri): theory + GenAI thread check

- Snowflake three layers: correct (storage/compute separation, per-warehouse compute and cache,
  immutable micro-partitions so reads don't lock). Add: cloud services layer holds metadata and does
  pruning; result cache lives there and is shared across warehouses; concurrent DML on the same table
  can still queue (writes, not reads); each warehouse is billed separately.
- GenAI thread: not done in Week 2. Options offered: (A) restart 30 min/day from Dec 12,
  (B) move it into dedicated blocks (half of Week 4 + all of Week 5), (C) decide by target role mix.
  Awaiting your choice.

## Dec 11 (Fri): first JD: Accenture AI Architect (applying as Data + AI Architect)

- Raw JD saved privately: `private/job-descriptions-raw/2026-12-11-accenture-ai-architect.md`.
  Logged in `job-descriptions/jd-log.md` and the roadmap doc's JD log.
- Reading: must-have is Snowflake; the AI work is Snowflake-native (Cortex Agents/Search/Analyst/
  AI Functions, Snowpark, Streamlit in Snowflake, Dynamic Tables, Streams/Tasks, RBAC, masking,
  observability) + RAG, agents, evals, guardrails. LangChain/LangGraph, dbt, Docker are good-to-have.
- Fit: DQF (Cortex agents on SAP in Snowflake) is the headline story for this JD; DataTalk maps to
  Cortex Analyst (text-to-SQL), be ready to compare open-source vs Snowflake-native.
- Proposed re-plan (awaiting OK): W3 Snowflake-native pipelines + AWS essentials/IAM; W4 Cortex AI
  (AI Functions, Search/RAG, Analyst + semantic model, Streamlit, Snowpark); W5 agents in production
  (Cortex Agents vs LangGraph, evals, guardrails, observability, cost); daily 30 min LangChain/LangGraph
  from W3; Docker/Terraform reduced to what the project needs.

## Dec 11 (Fri): decision on the re-plan

- You: stick to the current plan and keep building; learn Cortex AI later.
- Applied: no plan change. JD log updated. Cortex AI (Search, Analyst + semantic model, Agents,
  AI Functions, Streamlit/Snowpark) parked for after Dec 31.
- GenAI daily slot stays in the plan (30 min, LangChain this week); it needs a fixed time to happen.

## Dec 12 (Sat): -1 re-keying fix + late-arriving customer test

- Fix: incremental filter also selects orders with lines on '-1'; warn-level test counts '-1' lines. Correct.
- You caught a flaw in my suggested delete test: hard_deletes='invalidate' closes the version but the
  1900-backdated first version still covers 1990s orders (no '-1'), and re-inserting leaves a permanent
  gap in the snapshot. Your late-arriving-customer test (`hands-on/test_fact_orderline.sql`) is the right one.
- Test review: comment says 1995, code uses 1998-07-01; script lacks the dbt build + fact check after the
  customer arrives (step 3); you needed --vars order_lookback_days=60 just to load the old-dated order,
  which exposes the remaining gap: **late-arriving facts** are missed by a business-date watermark.
  Fix in Week 3: watermark on ingestion time (_loaded_at), not order date.
- Better test practice: zero-copy clone (CREATE DATABASE REVISION_DEV CLONE REVISION), run dbt against
  the clone, drop it after. No edits to RAW or the snapshot's history.
- Still open from Dec 11: filter `lines` to the selected orders.

## Dec 12 (Sat): Git workflow, PR template, merge strategy

- PR template at `.github/pull_request_template.md` (simple, general). Not shown on the first PR because
  GitHub reads templates only from `main`; paste once, auto-fills after merge. `.github` must NOT be git-ignored.
- Multiple templates: `.github/PULL_REQUEST_TEMPLATE/*.md`, chosen via `&template=` in the URL or
  `gh pr create --template`; no automatic branch matching.
- PR titles: conventional commits `type(scope): summary`. Merge: Squash and merge (title becomes the commit).
- Saved as `templates/git-pr-workflow.md`.

## Dec 14 (Mon): review of rbac_masking.sql

About 8/10. Notes: `hands-on/rbac_masking_review.md`.
Fix: mask only sits on RAW (no non-finance reader, so it hides nothing); dbt create-or-replace drops
column policies (post-hook / tag-based); CREATE OR REPLACE policy fails while attached; warehouse name.
Architect points: policy checks an access role (AR_PII_..._UNMASK), admin PII visibility as a decision,
governance role owns policies, dbt transformer role instead of SYSADMIN.

## Dec 14 (Mon): RBAC re-review, 9.5/10

All fixes + architect points done. Before running dbt as TR_DBT: transfer ownership of existing
SYSADMIN-owned objects (snapshot must not be dropped). Consequences: masked tables are leaf models
(mask applies to TR_DBT too); FR roles own nothing; make the mask check a dbt test; verify decimals.
Notes appended to `hands-on/rbac_masking_review.md`. Next: PR, then Week 3 (IAM first).
