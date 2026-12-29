# Pharmacy Workspace Spec (research: TMDA/Pharmacy Council TZ, GN 266/2020)
Actors: pharmacist(superintendent), dispenser, cashier, boss. SoD: preparer != final checker where staffed.
Workflow: RECEIVED -> VERIFIED -> PREPARED -> CHECKED -> DISPENSED | PARTIAL | CANCELLED
  OTC sale skips Rx. POM requires valid Rx (<=7 days, prescriber name+reg no).
  Controlled: + patient ID, register entry, running balance.
Screens: 1 Queue(list+search+status filter+KPI strip) 2 New Rx(form)
  3 Rx detail(lines,batch FEFO pick,totals,history) 4 Registers(Rx/controlled/expired, export)
  5 Expiry board(<=30/60/90d, expired hard-blocked from sale)
Line: catalogItemId, prescribedText, dispensedItem, qtyPrescribed, qtyDispensed,
  batchNo, expiry, unitPrice, directions. Generic substitution recorded both names.
Header: patient(name,phone,age,sex,allergies), prescriber(name,regNo,facility),
  rxDate, source(walk-in/paper/photo), payer(cash/mobile/NHIF/insurer+memberNo),
  total, paid, balance, dispenser, checker, counselled(bool+note), refillOfId, repeatsLeft
States: first-run CTA, empty queue, no-results, expired-Rx block, allergy banner,
  out-of-stock line -> partial, offline queued sync chip
KPIs: pending queue, dispensed today, expiry exposure 90d, partials outstanding
Retention: dispensing+controlled records >=5y, never hard-delete, cancel with reason
Phase 1 build: model extension + queue/detail/form screens + registers read view
Phase 2: FEFO auto-pick, label print, NHIF claim export, refill reminders
