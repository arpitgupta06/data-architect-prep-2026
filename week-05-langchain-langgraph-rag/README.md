# Week 5 · Dec 21-27 · LangChain, LangGraph and RAG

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

## Chain-risk-copilot this week
Agent/RAG layer on top of the gold layer: ask questions over blockchain data.
