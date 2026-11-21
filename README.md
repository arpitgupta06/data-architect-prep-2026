# data-architect-prep-2026

Public revision log: Data Architect interview prep, Nov 21 to Dec 31, 2026.

Goal: start applying on **Jan 1, 2027** with every skill revised, 10 project stories rehearsed and
8 system design prompts practiced. Roadmap doc: https://claude.ai/artifact/2Fi3dVsT8FsT24VD15bnYh

## Folder map

| Folder | What goes in it |
| --- | --- |
| `00-tracker/` | Self-rating, weekly checkpoints, flashcards. Update every Sunday. |
| `week-XX-*/` | One folder per week: `README.md` checklist, `notes/` (one file per day), `hands-on/` (code), `stories.md`, `mock-review.md` |
| `projects/chain-risk-copilot/` | Revision log for chain-risk-copilot: what each week adds to it. Code stays in its own repo. |
| `story-bank/` | STAR stories, one file per story, plus the project inventory |
| `system-design/` | The 8 design prompts; write your answer in each file |
| `job-descriptions/` | Raw JDs (one file per company) + `jd-log.md` summary |
| `cv/` | 90-second pitch, CV drafts |
| `private/` | Git-ignored: raw JDs, client-identifying notes. Never committed. |
| `templates/` | Copy these for daily notes, stories, design answers, mock reviews |

## How we proceed every day (about 3 hours)

1. **Recall (15 min)** — 5 flashcards from `00-tracker/flashcards.csv`, no notes.
2. **Theory (60 min)** — copy `templates/daily-note.md` to `week-XX/notes/YYYY-MM-DD-topic.md`; explain it out loud, then write it.
3. **Hands-on (75 min)** — code goes in `week-XX/hands-on/` or the chain-risk-copilot repo. Log what you built in `projects/chain-risk-copilot/README.md`.
4. **Project story (30 min)** — update the matching file in `story-bank/`.

Anything you can't answer cold becomes a new row in `flashcards.csv`.

## Weekends

- **Saturday** — mini-build tying the week together.
- **Sunday** — mock interview with Claude, then fill `week-XX/mock-review.md` and re-rate in `00-tracker/progress.md`.

## Working with Claude

- Say "Week N, day M, topic X" to start a session; Claude reads this folder for context.
- Drop a JD into `job-descriptions/` (or paste it in chat); Claude logs it and adjusts the plan.
- Tell Claude when you've updated the self-rating so it can rebalance hours.
