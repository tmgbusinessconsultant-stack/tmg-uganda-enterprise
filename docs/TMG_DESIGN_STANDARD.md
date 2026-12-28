# TMG Design Standard v1
Tokens: spacing 4/8/12/16/24/32; radius button12 card16 sheet24 chip20; touch min44 primary52 gap8.
Type: caption11 body13/14 title16/18 money tile15 bar19 total24 w900.
Color roles: navy brand/selected, green money/confirm/add, orange warning, red danger, grey disabled.
Skeleton: frozen header, frozen search/filter, content scrolls only, frozen bottom action, rare options in sheet/More.
Components: Header SearchBar CategoryChip ProductTile Stepper MoneyText PrimaryButton BottomBar CartLine StatusPill EmptyState Sheet.
Industry: config changes badge/label/fields only, never fork layout. Retail stock/barcode; Restaurant prep/table/modifiers; Pharmacy expiry/Rx; Salon duration/staff; Hardware unit/bulk; Fashion size/color.
Process: research, mockup, approve, build, screenshot, fix, commit. One screen at a time.

Responsive: compact<600 1pane bottomnav grid2 cartbar; medium600-839 rail grid3-4; expanded840-1199 2pane cart360-400; large1200+ cart412 maxwidth. Height<480 collapse header/banner. Adapt by LayoutBuilder width, never device.
