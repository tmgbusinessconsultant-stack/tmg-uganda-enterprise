# TMG Marketplace Masterplan (Audit 01-04, approved with corrections)
Vision: one identity, multiple workspaces; business runs itself,
customers discover/buy/book/pay/receive in same platform.

## Verified real
Firebase auth, tenant memberships, trusted devices; public_marketplace_listings;
cart -> marketplace_rfqs + chat + push; WhatsApp; payment webhooks/escrow/payouts.

## Corrections (P0)
- marketplace_goods: verify consumers before retiring, do not delete blindly
- No fabricated publish/SSL success (endpoint now honest 501)
- Stock reservation != POS sale; revenue once, at fulfilment
- Never auto-merge identities by phone/email; verified linking only
- Payments/refunds idempotent; duplicate webhook = no duplicate money
- Offline POS continues; cloud order confirms only with authoritative stock
- Cancel paths separate: reservation release / auth cancel / refund /
  customer credit / settlement reversal

## Workflow
RFQ -> seller confirms -> server creates marketplace_orders
-> atomic reserve -> deposit/full/COD -> webhook verifies
-> fulfilment creates POS receipt -> pickup/rider code
-> commission/payout ledger -> review

## Phases
1 Safety  2 Identity link + workspace switcher  3 Order engine
4 Orders inbox/POS  5 Money  6 Delivery  7 Sector variants  8 Global
