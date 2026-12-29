# Restaurant Workspace Spec
Actors: server, kitchen(KDS), cashier, manager(void/discount approve), boss
Order: OPEN -> FIRED(per course) -> PREPARING -> READY -> SERVED -> SETTLED | VOID(reason)
  Rounds: lines added to open order over time. Line: held|fired|preparing|ready|served|void
  Types: dine-in(table,covers,server) takeaway delivery(channel,phone,address,fee)
Line: catalogItemId,name,qty,unitPrice,modifiers(text+delta),note/allergy,course,station
Money: subtotal, discount(manager), serviceCharge%, tip(server), paid, balance,
  split even N / by line; tenders cash/mobile/card split
Kitchen: KDS board by station, ticket age timer, bump, 86 item = catalog stock 0/blocked
Stock: recipe BOM phase2; phase1 deduct catalog item qty on settle if tracked
KPIs: open tables/orders, covers today, avg ticket, sales today, avg prep mins
TZ: TBS premises, council licence, EFD fiscal receipt >=TZS11m turnover
Phase1: model+store+workspace(queue/KDS/menu-86) Phase2: recipe BOM, split-by-line UI, delivery channels
