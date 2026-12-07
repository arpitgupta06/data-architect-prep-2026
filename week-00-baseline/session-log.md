# Week 0 session log (Nov 20-25, 2026)

Summary of the Week 0 conversations with Claude: questions asked, your answers, suggestions and
decisions. Not a verbatim transcript.

---

## Nov 20: Revision roadmap created

- Request: a revision plan for Nov 21 - Dec 31 covering theory, practical and past-project challenges;
  job hunting from Jan 1, 2027. JDs to be shared along the way.
- Built: roadmap doc (https://claude.ai/artifact/2Fi3dVsT8FsT24VD15bnYh) with Week 0 + 6 weekly blocks,
  daily rhythm (recall 15 / theory 60 / hands-on 75 / story 30 min), Saturday build, Sunday mock,
  story bank, 8 system design prompts, JD log, January readiness checklist.
- Note: Nov 21 - Dec 31 is ~6 weeks, not one month.

## Nov 21: IAM least privilege added to Week 3

- Your request: in Week 3, revise the correct policy an architect assigns when one service uses
  another (e.g. EC2 using DynamoDB must NOT get DynamoDBFullAccess).
- Added to Week 3: one role per workload; scoped actions on specific ARNs; conditions
  (LeadingKeys, SourceVpce, PrincipalTag); permission boundaries, SCPs, resource policies,
  cross-account AssumeRole; Access Analyzer, policy simulator, last-accessed data.
- Exercise: 5 service pairs in `week-03-aws-pipelines/iam/`.

## Nov 21: Self-rating and "clean up the repo" explained

- Q: Where to rate myself, and how will Claude know?
  A: Self-rating table in the doc (now also `00-tracker/progress.md`). Tell Claude in chat when updated.
  Scale: 1 name only, 2 explain basics, 3 built with it, 4 debug + defend trade-offs, 5 design for enterprise.
- Q: What does "clean up the blockchain pipeline" mean?
  A: Make the repos interview-ready to screen-share: README (problem, diagram, stack, decisions),
  clear structure, run steps, no secrets/dead code, known limitations list.

## Nov 21: Revision folder and GitHub

- Created this folder structure (weeks, tracker, story bank, system design, JDs, CV, templates).
- Repo decision: **data-architect-prep-2026**, public. Raw JDs and client details go in `private/`
  (git-ignored); stories stay anonymised.
- Project name: **Chain-Risk-Copilot** (folder renamed from blockchain-pipeline).
- Later: **data-architect-handbook** repo with curated, cleaned notes (Week 6 task).

## Nov 21: Self-rating results (Now)

| Skill | Now | Target |
| --- | --- | --- |
| Snowflake | 3 | 4 |
| dbt | 3 | 4 |
| AWS | 2 | 4 |
| Python | 3 | 4 |
| SQL | 3 | 5 |
| Data modeling | 2 | 5 |
| Databases | 3 | 4 |
| Data engineering pipelines | 3 | 5 |
| Docker | 2 | 4 |
| Terraform | 2 | 4 |
| LangChain | 2 | 4 |
| LangGraph | 2 | 4 |
| RAG | 2 | 4 |

Plan changes made:
1. Data modeling (biggest gap, 2 -> 5): Week 1 is ~60% modeling, plus one modeling ADR per week
   for Chain-Risk-Copilot (Weeks 2-6).
2. LangChain / LangGraph / RAG all at 2: daily 30-min GenAI thread from Week 2 (hands-on 75 -> 45 min);
   Week 5 becomes consolidation.

## Nov 21: Systemic project structure

- Q: How do you build things systemically (folder structure, docs, what else to take care of)?
- A: Saved as `standards/project-structure.md`: 8 sections (layout, 4 levels of docs, reproducibility,
  quality gates, data discipline, ops/governance, GenAI specifics, way of working) + an audit score /16.
- Core principle: separate what changes for different reasons.
- Interview use: answer to "How do you set engineering standards for a team?"

## Nov 21-25: Project inventory and honest results

Projects (see `story-bank/projects-inventory.md`):

| Project | What it does | Scale | Team |
| --- | --- | --- | --- |
| DataTalk | Text-to-SQL agent with RAG; plain-English Q&A over the warehouse | ~1 GB/day, 4-5 sources, ~50 users | 7-9 |
| Chain-Risk-Copilot | Crypto compliance and fund tracing on Ethereum, with evidence | ~1.4 GB/day | ~10 |
| DQF | SAP -> Snowflake; 4 Cortex AI agents: load, diagnose, remediate, publish | ~1 GB/day, 10-15 stakeholders | ~9 |

Your concern: no numbers for time saved / cost / accuracy.
Advice: never invent numbers; interviewers always ask "how did you measure that?"
Instead: (1) scale numbers count, (2) reconstruct before vs after, (3) count things,
(4) measure for real during revision (Week 5 eval, pipeline runtime, credits), (5) word estimates
honestly ("about", "roughly", ranges).

Your answers -> result lines:
- DataTalk: ticket to tech team, 24-hour SLA -> self-serve plain-English answers. TODO: typical answer time now.
  Careful: 24h was the SLA, not actual time. Bigger win: tech team no longer runs ad-hoc SQL.
- Chain-Risk-Copilot: ~1 analyst-day manual trace -> automated evidence-backed trace. TODO: time now.
- DQF: remediation ~10 min (stored procedures) -> ~3-4 min (Cortex agents), ~60-70% faster.
  Expect "why AI for 6 minutes?" Stronger angles to confirm: no hand-coded rule per check,
  adaptive remediation, explanations for stakeholders.

## Outputs

- `cv/pitch.md`: 90-second pitch draft v1 (fill years + 2 times, rehearse with a timer).
- `story-bank/11-dqf-cortex-agents.md`: new story.

## Open items carried into Week 1

- [ ] Fill pitch brackets and rehearse
- [ ] Confirm DataTalk answer time and Chain-Risk-Copilot trace time
- [ ] Confirm DQF's stronger value angles
- [ ] Repo tidy + audit (standards/project-structure.md) for Chain-Risk-Copilot and DataTalk: this weekend
- [ ] Flashcards: first 20
