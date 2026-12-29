# School Workspace Spec
Actors: bursar, head teacher, class teacher, parent, boss
Lifecycle: enquiry->admitted(active)->promoted|withdrawn|graduated (never delete)
Fees: structure by class+term+boarding/day, charges(tuition,meals,transport,exam,uniform),
  bursary/discount approved, invoice per term, instalments, receipt no, method+ref
  (cash/M-Pesa/Mixx/Airtel/bank/control no), arrears ageing, payment plan, WhatsApp statement
TZ: Commissioner-approved fees (Education Act s.58), registered school, NECTA candidates
KPIs: enrolment, collection % term, arrears total, defaulters count
Tabs: Students(search,class filter) | Defaulters(sorted by balance) | Classes(summary)
Phase1: model charges+payments ledger, workspace, record payment, add charge
Phase2: attendance, marks/report cards, promotion run, bulk term billing
