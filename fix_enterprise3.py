import pathlib
pairs = [
  ("Registered Boss Phone", "Registered Owner Phone"),
  ("Check number with your Boss.", "Check number with your Owner / Manager."),
  ("Boss accounts can create", "Owner accounts can create"),
  ("STAFF ACCESS & PIN SECURITY (BOSS CONTROLLED)", "STAFF ACCESS & PIN SECURITY (OWNER CONTROLLED)"),
  ("BOSS \u2194 ALL WORKERS CHAT", "OWNER \u2194 ALL WORKERS CHAT"),
  ("BOSS \u2194 BRANCH CHAT", "OWNER \u2194 BRANCH CHAT"),
  ("BOSS SUPPLIER ORDERS", "OWNER SUPPLIER ORDERS"),
  ("BOSS SECURITY PIN", "OWNER SECURITY PIN"),
  ("Update your 4-digit Boss PIN below.", "Update your 4-digit Owner PIN below."),
  ("New 4-Digit Boss PIN", "New 4-Digit Owner PIN"),
  ("Boss PIN updated successfully!", "Owner PIN updated successfully!"),
  ("Broadcast Ad / Offer to All Boss Dashboards", "Broadcast Ad / Offer to All Executive Dashboards"),
  ("HOW TO PRINT RECEIPTS & MESSAGE BOSS:", "HOW TO PRINT RECEIPTS & MESSAGE OWNER:"),
  ("MESSAGE BOSS", "MESSAGE OWNER"),
  ("Send a photo or message to Boss in Boss \u2194 Worker Chat", "Send a photo or message to Owner in Owner \u2194 Worker Chat"),
  ("Need Boss Help? Use \"MESSAGE BOSS\"", "Need Owner Help? Use \"MESSAGE OWNER\""),
  ("Enter the Boss Name, Phone (+256...)", "Enter the Owner Name, Phone"),
  ("on their Boss Dashboard", "on their Executive Dashboard"),
  ("HOW TO MANAGE BRANCHES & STAFF PIN SECURITY (BOSS ONLY):", "HOW TO MANAGE BRANCHES & STAFF PIN SECURITY (OWNER ONLY):"),
  ("Change Your Boss PIN:", "Change Your Owner PIN:"),
  ("so Boss can track debtor balances", "so Owner can track debtor balances"),
  ("Message cashiers via Boss \u2194 Worker Chat", "Message cashiers via Owner \u2194 Worker Chat"),
  ("roleLabel: 'Boss PIN'", "roleLabel: 'Owner PIN'"),
  ("Worker PIN must be different from Boss PIN", "Worker PIN must be different from Owner PIN"),
  ("Boss Note:", "Owner Note:"),
  ("share your current delivery location with Boss.", "share your current delivery location with Owner."),
  ("Hello Boss, TMG Price Update:", "Hello Owner, TMG Price Update:"),
  ("Boss PIN was reset", "Owner PIN was reset"),
  ("Sent by Boss to", "Sent by Owner to"),
  ("Disputed by Boss:", "Disputed by Owner:"),
  ("Boss confirmed receipt", "Owner confirmed receipt"),
  ("Confirmed Received by Boss", "Confirmed Received by Owner"),
  ("recordedBy: loggedInUserName.isEmpty ? 'Boss'", "recordedBy: loggedInUserName.isEmpty ? 'Owner'"),
  ("authorizedBy: loggedInUserName.isEmpty ? 'Boss'", "authorizedBy: loggedInUserName.isEmpty ? 'Owner'"),
  ("Contact Boss to reactivate.", "Contact Owner to reactivate."),
  ("Missing sales or closed shift >24h without reason. Boss review required!", "Missing sales or closed shift >24h without reason. Owner review required!"),
  ("'Boss'", "'Owner'"), # defaults in models - safe, display only
  ("Boss: ${business.bossName}", "Owner: ${business.bossName}"),
  ("Client / Boss:", "Client / Owner:"),
  ("Photos Attached:", "Photos Attached:"), # keep
  ("Boss Photos", "Owner Photos"),
  ("suspended bosses via", "suspended owners via"),
  ("advise ${biz.bossName}", "advise ${biz.bossName}"), # keep name
  ("send photos/voice notes to Boss", "send photos/voice notes to Owner"),
  ("Worker PINs are managed strictly by your Boss.", "Worker PINs are managed strictly by your Owner."),
  ("Kato Musa (Boss)", "Kato Musa (Owner)"),
  ("Copy Boss!", "Copy Owner!"),
  ("TMG Admin (Kampala)", "TMG Admin"), # remove local label from demo chat
  ("Hello Kato, your Saturday sales rose 18%! Remember 100k UGX balance is due in 3 days.", "Hello Kato, your Saturday sales rose 18%! Remember your balance is due in 3 days."),
]
# fix hardcoded currency line 750 separately - use formatMoney
import re
for p in pathlib.Path("lib").rglob("*.dart"):
    t = p.read_text(encoding="utf-8")
    orig = t
    for a,b in pairs:
        if a!=b: t = t.replace(a,b)
    # UGX/mo hardcoded
    t = t.replace("(${fee.toStringAsFixed(0)} UGX/mo)", "(${widget.store.formatMoneyForCurrency(fee, widget.store.currencyCode)}/mo)")
    if t != orig:
        pathlib.Path(str(p)+".bakent3").write_bytes(orig.encode("utf-8"))
        p.write_text(t, encoding="utf-8")
        print(f"Fixed {p}")
