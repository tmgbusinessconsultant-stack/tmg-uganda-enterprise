# TMG Screen Standard v1
## Per-screen pipeline
1 Scenario research: actor, job, workflow, regulator, documents, exceptions
2 Domain: master vs transaction, status workflow, ledger effect, numbering,
  audit (who/what/when/before/after/reason), RBAC, segregation of duties
3 Spec: list/detail/form, fields, validation, search/filter/sort, 1 primary action
4 States: first-run, empty, no-results, loading, partial, error, offline,
  permission, success, overflow. Empty != no-results. Error = what+why+next step.
5 Offline: local truth, outbox+idempotency, per-record sync state,
  conflict rule per type (money/stock = server authoritative)
6 Build: model -> store+persistence -> engine -> screen -> navigation wiring
7 Verify: unit+widget tests, analyze clean, screenshots of states, device QA
8 Ship: commit+push, gaps to backlog, never claim done without evidence
## Screen anatomy
Header(title,branch,period) KPI strip(max4) Search+filters List(cards, status chip,
amount right-aligned) FAB/primary action Detail(header,lines,totals,history,audit)
Form(labels,inline validation,keyboard type,preserve input on error,confirm destructive)
## Definition of Done
[ ] Research doc  [ ] Spec+states  [ ] CRUD+workflow  [ ] Persistence+sync
[ ] RBAC  [ ] Audit  [ ] Empty/error/offline  [ ] Tests  [ ] Analyze  [ ] Device QA
