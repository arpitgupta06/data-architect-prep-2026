# Week 5 · Dec 25-29 (moved from Dec 21-27) · LangChain, LangGraph and RAG

**Consolidation week.** Theory was covered by the GenAI thread in Weeks 2-4; this week is the DataTalk rebuild, evals, MCP and guardrails.

Full theory list: see the roadmap doc, Week 5.

## Hands-on checklist
- [ ] Rebuild DataTalk flow from memory: schema RAG -> SQL -> validate -> self-heal -> HITL
- [ ] 30-question eval set scored in LangSmith
- [ ] Small MCP server exposing Snowflake/Postgres metadata
- [ ] Guardrails: block DDL/DML without approval, mask PII, cap token spend

## Stories to rehearse
- [ ] Why LangGraph over Google ADK and plain LangChain
- [ ] Schema RAG chunking strategy
- [ ] Self-healing SQL retry loop
- [ ] HITL for dangerous writes with interrupt
- [ ] LangGraph agents on Microsoft Foundry

## Architect question of the week
> Design an enterprise AI assistant over a 2,000-table warehouse. Accurate, secure, cheap.

Write your answer in `architect-question.md`.

## Sales & procurement platform this week
Agent/RAG over the gold layer: questions on orders, suppliers, late invoices; eval set; guardrails.

## Modeling decision (ADR)
- [ ] Semantic layer for text-to-SQL over the gold layer -> `projects/sales-procurement-platform/decisions/`
