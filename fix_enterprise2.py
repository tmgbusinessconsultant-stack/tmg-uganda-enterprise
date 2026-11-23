import pathlib
# ONLY visible strings - exact matches from your audit
pairs = [
  ("Search client by Boss name, +256 phone, sector, or branch...", "Search client by Owner name, phone, sector, or branch..."),
  ("Boss / Owner Full Name *", "Owner / Executive Full Name *"),
  ("Owner / Boss Full Name *", "Owner / Executive Full Name *"),
  ("Boss Phone (+256...) *", "Owner Phone *"),
  ("Reset Forgotten Boss PIN", "Reset Forgotten Owner PIN"),
  ("Please ask your Boss to open Boss Dashboard", "Please ask your Business Owner / Manager to open Executive Dashboard"),
  ("4-digit Boss PIN", "4-digit Owner PIN"),
  ("Hello TMG Support, I need help resetting my 4-digit Boss PIN.", "Hello TMG Support, I need help resetting my 4-digit Owner PIN."),
  ("Contact the Business Boss to issue", "Contact the Business Owner to issue"),
  ("Boss Dashboard Demo", "Executive Dashboard Demo"),
  ("Text('Boss')", "Text('Owner')"),
  ("Secret 4-Digit Boss PIN *", "Secret 4-Digit Owner PIN *"),
  ("Forgot Boss PIN?", "Forgot Owner PIN?"),
  ("SIGN IN TO BOSS DASHBOARD", "SIGN IN TO EXECUTIVE DASHBOARD"),
  ("GO TO BOSS DASHBOARD", "GO TO EXECUTIVE DASHBOARD"),
  ("Boss 4-Digit PIN *", "Owner 4-Digit PIN *"),
  ("Confirm Boss PIN *", "Confirm Owner PIN *"),
  ("Choose a strong 4-digit Boss PIN", "Choose a strong 4-digit Owner PIN"),
  ("Boss PIN and Confirm PIN do not match.", "Owner PIN and Confirm PIN do not match."),
  ("Boss PIN and Cashier PIN must be different.", "Owner PIN and Cashier PIN must be different."),
  ("Boss 4-Digit PIN (Non-Sequential) *", "Owner 4-Digit PIN (Non-Sequential) *"),
  ("Boss View", "Owner View"),
  ("MESSAGE BOSS", "MESSAGE OWNER"),
  ("Explain details to Boss", "Explain details to Owner"),
  ("Only Boss or Admin accounts can create workspace backups.", "Only Owner or Admin accounts can create workspace backups."),
  ("Attach Photo (${bossPhotos.length}", "Attach Photo (${bossPhotos.length}"), # keep variable, skip
]
targets = [
  "lib/features/authentication/auth_gate_screen.dart",
  "lib/features/admin/admin_panel_screen.dart",
  "lib/features/onboarding/first_run_wizard_sheet.dart",
  "lib/features/operations/supplier_orders_view.dart",
  "lib/features/retail/worker_terminal_screen.dart",
  "lib/features/settings/data_management_screen.dart",
]
for f in targets:
    p = pathlib.Path(f)
    if not p.exists(): continue
    t = p.read_text(encoding="utf-8")
    orig = t
    for a,b in pairs:
        if a==b: continue
        t = t.replace(a,b)
    if t != orig:
        pathlib.Path(str(p)+".bakent2").write_bytes(orig.encode("utf-8"))
        p.write_text(t, encoding="utf-8")
        print(f"Fixed {f}")
    else:
        print(f"No change {f}")
