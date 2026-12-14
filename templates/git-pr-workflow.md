# Git and pull request workflow

How every change in this repo goes from a branch to `main`. Written Dec 12 while merging
`feature/snowflake-dbt`. Also a ready answer to "How would you standardise Git workflow for a team?"

---

## 1. Branch names

`<type>/<short-description>` in lowercase with hyphens.

| Type | Use for | Example |
| --- | --- | --- |
| `feature/` | new capability | `feature/rbac-masking` |
| `fix/` | bug fix | `fix/fct-late-arriving-facts` |
| `docs/` | documentation only | `docs/week-02-session-log` |
| `refactor/` | restructure, no behaviour change | `refactor/generic-scd2-tests` |
| `chore/` | tooling, config, dependencies | `chore/dbt-core-upgrade` |

Always branch from an up-to-date `main` (see section 6).

---

## 2. PR titles: conventional commit style

```
<type>(<scope>): <what it does, imperative, lowercase>
```

- **type**: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `perf`
- **scope**: the area touched, e.g. `dbt`, `snowflake`, `rbac`, `airflow`, `terraform`, `week-02`
- **summary**: imperative mood ("add", not "added" / "adds"), no full stop, under ~72 characters
- Breaking change: add `!` after the scope, e.g. `feat(dbt)!: change fct_order_line grain`

| Bad | Good |
| --- | --- |
| `Feature/snowflake dbt` (just the branch name) | `feat(dbt): add SCD2 dim_customer and incremental fct_order_line` |
| `fixed stuff` | `fix(dbt): re-key order lines stuck on the unknown customer` |
| `RBAC` | `feat(snowflake): add RBAC roles and masking policy for customer balance` |
| `updated readme` | `docs: add calendar update to README` |

**Why the title matters:** with *Squash and merge* (section 4), the PR title becomes the one
commit message on `main`. A good title = a readable history and an easy changelog.

---

## 3. PR description template

- File: `.github/pull_request_template.md` (committed; never in `.gitignore`).
- GitHub only reads it from the **default branch (`main`)**. The PR that first adds the template
  can't use it; paste it by hand once, and every later PR opens pre-filled.
- Sections: What, Why, Changes, How I tested it, Checklist, Notes.

**Several templates (optional, for teams with very different kinds of change):**

```
.github/
├── pull_request_template.md        <- default when you don't choose
└── PULL_REQUEST_TEMPLATE/
    ├── dbt.md
    └── docs.md
```

GitHub doesn't match templates to branches. Choose one when opening the PR:
- Browser: add `&template=dbt.md` to the compare URL, e.g.
  `https://github.com/<user>/<repo>/compare/main...feature/x?expand=1&template=dbt.md`
- CLI: `gh pr create --template dbt.md`

For this repo, one general template is enough.

---

## 4. Merge strategy: which button to press

| Option | What lands on `main` | Use when |
| --- | --- | --- |
| **Squash and merge** | ONE commit per PR (all branch commits combined), message = PR title | Default for feature branches. Clean, linear history; WIP commits ("fix typo", "try again") disappear. |
| **Create a merge commit** | All branch commits + a merge commit | You want to keep each commit (several authors, meaningful step-by-step commits, long-lived branches). History gets noisy. |
| **Rebase and merge** | All branch commits replayed on top of `main`, no merge commit | Linear history AND you want every commit kept. Commits must already be clean. |

**This repo: Squash and merge.** One PR = one commit = one revision step.

Optional repo setting (Settings > General > Pull Requests): allow only squash merging, set the
default squash message to "Pull request title and description", tick "Automatically delete head branches".

---

## 5. Before pressing merge

- [ ] Title follows section 2
- [ ] Description filled (template)
- [ ] `dbt build` / tests pass locally; CI green once CI exists (Week 4)
- [ ] `git status` clean: no secrets, `venv/`, `target/`, `logs/`
- [ ] Self-review the "Files changed" tab once, as if you were the reviewer

---

## 6. After merging: start the next branch from fresh `main`

```bash
git checkout main
git pull origin main                     # get the squashed commit
git branch -D feature/snowflake-dbt      # -D: squash makes git think it's unmerged
git push origin --delete feature/snowflake-dbt   # skip if GitHub auto-deleted it
git checkout -b feature/rbac-masking     # next piece of work
```

Never keep working on a branch after it's squash-merged: its commits no longer exist on `main`,
so the next PR from it would show old changes again.
