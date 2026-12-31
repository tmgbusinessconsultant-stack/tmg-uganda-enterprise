# TMG Premium Login - Design Gap Log
Standard: mockup image (navy header, gold wave, overlapping white card, skyline footer)
Rule: log every deviation per phase; close only after screenshot verification.

| ID | Phase | Gap vs mockup | Severity | Status |
|---|---|---|---|---|
| G-001 | 0 | Current login not yet screenshot-compared to mockup | High | Open |
| G-002 | 1 | No transparent swoosh logo asset; only assets/icon/tmg_app_icon.png | High | Open |
| G-003 | 1 | No skyline footer asset | Medium | Implemented - pending screenshot |
| G-004 | 1 | No Google/Microsoft brand assets | Medium | Implemented - pending screenshot |
| G-005 | 1 | Sign In green + long label vs mockup navy "Sign In" | High | Implemented - pending screenshot |
| G-006 | 1 | No Remember me; quick-account picker exists instead | Medium | Implemented - pending screenshot |
| G-007 | 1 | SSO hidden in More Options vs mockup visible; test expects hidden | High | Implemented - pending screenshot |
| G-008 | 1 | No Create/Marketplace/Help tiles; marketplace only in auth_gate | High | Implemented - pending screenshot |
| G-009 | 1 | Segmented SignIn/Create inside card vs mockup none | Medium | Implemented - pending screenshot |
| G-010 | 2 | F8: language+market first visit, version footer missing on login | Medium | Implemented - pending screenshot |
| G-011 | 2 | F4: asterisk labels, floating labels vs label-above; mockup floating - mockup wins visual, F4 wins validation/autofill | Low | Accepted |
| G-012 | 2 | F8 expanded split 50/50 vs mockup centered card; centered max560 first, split later | Medium | Open |
| G-013 | 5 | Tile label 'Create Workspace' vs mockup 'Create Account' (app terminology/tests) | Low | Accepted |
| G-014 | 4 | PIN label 'Secret 4-Digit PIN *' retained vs mockup 'PIN' (role clarity) | Low | Accepted |
| G-015 | 3 | Guest Demo Sandbox link retained below card content, absent in mockup | Low | Accepted |
| G-016 | 5 | Marketplace/Help fall back to in-login route/dialog when callbacks null (native) | Medium | Implemented - pending screenshot |
| G-017 | 3 | Segmented control retained on Create tab only (back-to-sign-in path) | Low | Accepted |
