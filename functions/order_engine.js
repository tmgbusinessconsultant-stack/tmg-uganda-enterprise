// Pure order-engine decisions, unit-tested without Firebase.
function planReservation(items, catalogById) {
  const lines = [];
  let hold = false;
  for (const raw of items || []) {
    const productId = String(raw.productId || "");
    const qty = Number(raw.quantity || 0);
    const item = catalogById[productId];
    if (!productId || !(qty > 0)) { hold = true; lines.push({productId, qty, state:"INVALID"}); continue; }
    if (!item || item.trackStock !== true) { lines.push({productId, qty, state:"UNTRACKED"}); continue; }
    const available = Number(item.stockQty || 0) - Number(item.reservedQty || 0);
    if (available < qty) { hold = true; lines.push({productId, qty, state:"INSUFFICIENT", available}); }
    else lines.push({productId, qty, state:"RESERVE", available});
  }
  return { hold, lines };
}
function orderTotal(items) {
  return (items || []).reduce((s, i) => s + Number(i.quantity || 0) * Number(i.unitPrice || 0), 0);
}
module.exports = { planReservation, orderTotal };
