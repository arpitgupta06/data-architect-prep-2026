# How to structure a project systemically

A systemic project answers the same questions in the same places, so anyone can find anything
without asking you. Use this as the checklist for the sales & procurement platform, DataTalk, Chain-Risk-Copilot and every future project.
It is also your answer to "How do you set engineering standards for a team?"

**Core principle:** separate what changes for different reasons. Code, configuration, infrastructure,
orchestration and documentation each have one home.

---

## 1. Predictable folder layout

```
<project>/
├── README.md              # what, why, architecture diagram, quick start
├── docs/
│   ├── architecture.md    # context -> containers -> components (C4 style)
│   ├── adr/               # one decision per file: 0001-use-snowflake.md
│   ├── data-dictionary.md # every table/column, grain, owner, PII flag
│   └── runbook.md         # deploy, rerun, backfill, recover, on-call
├── src/<package>/         # code by layer: ingestion/, transform/, agents/, api/
├── dbt/                   # models/staging -> intermediate -> marts
├── orchestration/         # DAGs only; they call src/, no business logic inside
├── infra/terraform/       # modules/ + envs/dev, envs/prod
├── tests/                 # unit/, integration/, data_quality/
├── config/                # per-environment settings (never secrets)
├── scripts/               # one-off utilities
├── notebooks/             # exploration only; never imported by src/
├── .env.example           # every variable listed, no real values
├── pyproject.toml + lock  # pinned dependencies
├── Makefile               # make setup | test | lint | run
├── docker-compose.yml     # local stack
└── .github/
    ├── workflows/         # CI
    └── pull_request_template.md
```

Checklist:
- [ ] A new person can guess where any file lives without searching
- [ ] No business logic in DAGs, notebooks or Terraform
- [ ] Config and secrets are outside the code

## 2. Documentation at four levels

| Document | Question it answers | Reader |
| --- | --- | --- |
| README | What is this and how do I run it in 5 minutes? | Anyone, recruiters |
| Architecture doc | How do the parts fit together? | Engineers, architects |
| ADRs | Why X over Y? | Future you, reviewers, interviewers |
| Runbook + data dictionary | How do I operate it, what does the data mean? | Operators, analysts |

README must have: problem statement, architecture diagram, stack, quick start, project structure,
key decisions (links to ADRs), known limitations, roadmap.

ADR format (see `templates/adr.md`): context, decision, alternatives considered, consequences
(cost, security, operations). ADRs are the most architect-signalling artifact you can show.

## 3. Reproducibility

- [ ] Dependencies pinned (pyproject + lock file, dbt packages pinned, Terraform provider versions pinned)
- [ ] One-command setup: `make setup`
- [ ] Local services via docker compose
- [ ] Sample/seed data so the pipeline runs without production access
- [ ] Same command works on a fresh machine (test it)

## 4. Quality gates

- [ ] Linter + formatter (ruff), type checks (mypy or pyright)
- [ ] pre-commit hooks run them before every commit
- [ ] Test pyramid: many unit tests, some integration tests, data tests (dbt tests, contracts)
- [ ] CI runs lint, tests, `dbt build` on changed models, `terraform plan`
- [ ] Merge blocked unless CI is green

## 5. Data-specific discipline

- [ ] Layered storage: bronze (raw) -> silver (clean) -> gold (business-ready)
- [ ] Naming conventions: `stg_`, `int_`, `fct_`, `dim_`; snake_case; units in column names (`amount_usd`)
- [ ] Every model documents its grain
- [ ] Data contracts at system boundaries (schema, types, nullability, SLAs)
- [ ] Idempotent loads: a rerun never duplicates data
- [ ] Backfill path designed, not improvised
- [ ] Freshness, volume, schema and distribution checks
- [ ] Lineage visible (dbt docs, OpenLineage)
- [ ] PII identified and masked

## 6. Operations and governance

- [ ] Structured (JSON) logging with correlation IDs
- [ ] Metrics + alerts on failures, freshness breaches, cost spikes
- [ ] Least-privilege IAM: one role per workload, no `*FullAccess` in prod
- [ ] Secrets in a vault (AWS Secrets Manager, Snowflake secrets), never in git
- [ ] Cost tags on every cloud resource; budgets and resource monitors
- [ ] RBAC designed per team/function

## 7. GenAI-specific (agents, RAG)

- [ ] Prompts versioned as files, not inline strings
- [ ] Evaluation dataset + automated eval in CI (LangSmith, Ragas, DeepEval)
- [ ] Guardrails: input validation, output validation, PII, prompt injection
- [ ] Human-in-the-loop for destructive actions
- [ ] Tracing for every run; token cost and latency tracked
- [ ] Model choice behind a config flag (model-agnostic)

## 8. Repeatable way of working

- [ ] Templates for notes, ADRs, PRs, stories (consistency comes from copying, not remembering)
- [ ] Conventional commits: `feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `chore:`
- [ ] Branch per change, PR with template, review checklist
- [ ] Tags/releases for milestones (`v0.1-ingestion`, `v0.2-dbt`)
- [ ] CHANGELOG.md updated per release

---

## Quick audit score

Rate a project 0-2 on each of the 8 sections (0 = missing, 1 = partial, 2 = done). 
12+ out of 16 = interview-ready.

| Section | sales-procurement-platform | DataTalk |
| --- | --- | --- |
| 1. Layout | | |
| 2. Documentation | | |
| 3. Reproducibility | | |
| 4. Quality gates | | |
| 5. Data discipline | | |
| 6. Ops and governance | | |
| 7. GenAI | | |
| 8. Way of working | | |
| **Total /16** | | |
