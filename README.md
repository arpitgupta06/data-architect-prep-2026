# data-architect-prep-2026

Public revision log: Data Architect interview prep, Nov 21 to Dec 31, 2026.

Goal: start applying on **Jan 1, 2027** with every skill revised, 10 project stories rehearsed and
8 system design prompts practiced. Roadmap doc: https://claude.ai/artifact/2Fi3dVsT8FsT24VD15bnYh

## Folder map

| Folder | What goes in it |
| --- | --- |
| `00-tracker/` | Self-rating, weekly checkpoints, flashcards. Update every Sunday. |
| `week-XX-*/` | One folder per week: `README.md` checklist, `notes/` (one file per day), `hands-on/` (code), `stories.md`, `mock-review.md`, `session-log.md` (summary of sessions with Claude) |
| `projects/sales-procurement-platform/` | The revision's hands-on project (sales & procurement domain): what each week adds, ADRs, diagrams, `rebuild.md` (new-account runbook). |
| `story-bank/` | STAR stories, one file per story, plus the project inventory |
| `system-design/` | The 8 design prompts; write your answer in each file |
| `job-descriptions/` | Raw JDs (one file per company) + `jd-log.md` summary |
| `cv/` | 90-second pitch, CV drafts |
| `private/` | Git-ignored: raw JDs, client-identifying notes. Never committed. |
| `standards/` | Reusable standards: `project-structure.md` (systemic project checklist + audit score) |
| `templates/` | Copy these for daily notes, stories, design answers, mock reviews |

## How we proceed every day (about 3 hours)

1. **Recall (15 min)** — 5 flashcards from `00-tracker/flashcards.csv`, no notes.
2. **Theory (60 min)** — copy `templates/daily-note.md` to `week-XX/notes/YYYY-MM-DD-topic.md`; explain it out loud, then write it.
3. **Hands-on (75 min)** — code goes in `week-XX/hands-on/` or the sales & procurement platform. Log what you built in `projects/sales-procurement-platform/README.md`.
   From Week 2 (Dec 6) hands-on is 45 min, and 30 min goes to the **GenAI thread** (see below).
4. **Project story (30 min)** — update the matching file in `story-bank/`.

Anything you can't answer cold becomes a new row in `flashcards.csv`.

## Threads across weeks (added Nov 21 after self-rating)

| Week | Modeling decision for the sales & procurement platform (ADR) | GenAI thread, 30 min/day |
| --- | --- | --- |
| 1 | Main topic: about 60% of the week | - |
| 2 | Snapshot vs incremental SCD2 for customer/vendor dims | LangChain: LCEL, Runnables, tools, structured output, create_agent |
| 3 | Event model for streaming/CDC: keys, ordering, late data | LangGraph: StateGraph, reducers, conditional edges, checkpointers, interrupt |
| 4 | Schema for agent memory and vector metadata | RAG: chunking, embeddings, hybrid search, reranking, vector store choice |
| 5 | Semantic layer for text-to-SQL over the gold layer | Consolidation inside the main topic |
| 6 | Review all ADRs; pick 2 to present in mocks | - |

ADRs go in `projects/sales-procurement-platform/decisions/` (copy `templates/adr.md`).
GenAI thread notes go in `week-XX/notes/` with the prefix `genai-`.

## Calendar update (Dec 7)

Week 1 ran to Dec 5, so the remaining weeks shift:

| Week | Topic | New dates |
| --- | --- | --- |
| 1 | SQL, databases, modeling | Nov 23 - Dec 5 |
| 2 | Snowflake + dbt | Dec 6-12 |
| 3 | AWS + pipelines (incl. IAM) | Dec 13-19 |
| 4 | Python, Docker, Terraform | Dec 20-24 (shortened) |
| 5 | GenAI consolidation | Dec 25-29 |
| 6 | Mocks + launch prep | Dec 30-31, mocks continue Jan 1-7 |

Week 1 carry-overs: 15 SQL problems (one a day in recall), EXPLAIN plans, star vs Data Vault vs OBT ADR.

## Calendar update (Dec 22)

Week 3 ran long, so Week 4 is folded into it (Docker/Terraform learned inside the CDC pipeline).

| Dates | Focus |
| --- | --- |
| Dec 22 | Snowflake -> S3 storage integration (last IAM piece) |
| Dec 23 | Debezium + Kafka + Postgres (docker compose), order simulator, change events |
| Dec 24 | S3 -> Snowpipe -> RAW (_loaded_at); dbt latest-per-key, deletes, load-time watermark |
| Dec 25-29 | Week 5: LangChain, LangGraph, RAG, DataTalk rebuild |
| Dec 30-31 | Week 6: mocks + CV; mocks continue Jan 1-7 |

Dropped: IAM exercises 3-4 (question bank instead), Airflow build (design discussion only), standalone Week 4.

## Weekends

- **Saturday** — mini-build tying the week together.
- **Sunday** — mock interview with Claude, then fill `week-XX/mock-review.md` and re-rate in `00-tracker/progress.md`.

## Working with Claude

- Say "Week N, day M, topic X" to start a session; Claude reads this folder for context.
- Drop a JD into `job-descriptions/` (or paste it in chat); Claude logs it and adjusts the plan.
- Tell Claude when you've updated the self-rating so it can rebalance hours.
