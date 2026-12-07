# DQF: Data Quality Factory with Snowflake Cortex agents

**Situation** (one line, with scale): SAP data (~1 GB/day) loaded into Snowflake for 10-15 stakeholders; team of ~9.

**Task** (what you owned):

**Action** (2-3 decisions + alternatives rejected):
- Four agents: load (raw -> staging), diagnose (vs data dictionary), remediate, publish (gold)
- Why Cortex AI inside Snowflake vs an external LLM framework?

**Result** (a number):
Remediation per run dropped from ~10 min (stored procedures) to ~3-4 min with Cortex agents, roughly 60-70% faster, on ~1 GB/day of SAP data.

**What I'd do differently now:**
