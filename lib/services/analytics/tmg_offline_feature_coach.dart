import 'ai_workspace_memory_engine.dart';
import '../../core/constants/business_types.dart';
import '../../features/unified_agenda/services/unified_agenda_engine.dart';
import '../offline/tmg_store.dart';
import 'tmg_ai_analyst.dart';

class TmgOfflineFeatureCoach {
  /// Role-specific quick-help & analytics chips shown in the AI Co-Pilot
  static List<String> suggestedPrompts(String role, BusinessType sector) {
    if (role == 'PERSONAL') {
      return const [
        'Summarize my personal wallets & budget',
        'What is on my personal agenda & calendar?',
        'How do I save & organize documents in my Vault?',
        'How does my Personal Account work offline & online?',
      ];
    }
    final config = BusinessTypeConfig.configs[sector]!;
    if (role == 'WORKER') {
      return [
        'How do I use POS & barcode scanner?',
        'How do I apply discounts & payment methods?',
        'How do I print receipts & send photos/voice?',
        'How do I close shop (24h rule)?',
        'Which ${config.itemLabel.toLowerCase()}s are low in my branch?',
        'Sector tips for ${config.title}',
      ];
    }
    if (role == 'SUPERVISOR') {
      return const [
        'Which goods have the fastest movement rate?',
        'Check low stock & expiring items',
        'How do I restock, transfer stock & approve credit?',
      ];
    }
    if (role == 'SUPPLIER') {
      return const [
        'How do I confirm purchase orders?',
        'How do I share live GPS drop-off?',
        'How do I update my 6-digit Supplier PIN?',
      ];
    }

    if (role == 'ADMIN') {
      return [
        'How do I register a new client business?',
        'How do I verify MoMo & unlock shops?',
        'How do I set 30-day price notices & Gemini AI?',
        'Who has overdue subscription balances?',
        'Draft MoMo reminders (Clients Due)',
      ];
    }
    return [
      'How do I use my ${config.title} features?',
      'How do I use Power BI & export reports?',
      'How do I hire, change PIN, or fire a worker?',
      'Analyze my profit margin & health score',
      'Which branch is performing best?',
      'Any expiring, low, or dead stock alerts?',
    ];
  }

  /// Deep offline Q&A covering live metrics, app feature walkthroughs & sector best practices
  static String answerQuestion(TmgStore store, String question) {
    final q = question.toLowerCase().trim();
    final role = store.isPersonalWorkspace
        ? 'PERSONAL'
        : (store.currentUserRole ?? 'BOSS');

    if (role == 'PERSONAL') {
      final wallets = store.personalWalletsForUser(store.activeBusiness.id);
      final walletLines = wallets.isEmpty
          ? '- Primary Wallet: ${store.currencyCode} 0'
          : wallets
                .map(
                  (w) =>
                      '- ${w.name} (${w.type}): ${w.currencyCode} ${w.balance.toStringAsFixed(0)}',
                )
                .join('\n');
      final agendaBrief = UnifiedAgendaEngine.buildMorningBriefingText(store);
      if (q.contains('agenda') ||
          q.contains('calendar') ||
          q.contains('schedule') ||
          q.contains('due') ||
          q.contains('holiday') ||
          q.contains('reminder')) {
        return 'YOUR PERSONAL AGENDA & UPCOMING SCHEDULE:\n$agendaBrief\n\nTip: Tap the Calendar icon at the top of your Personal Space to view month dates, public holidays, or add personal reminders.';
      }
      if (q.contains('vault') ||
          q.contains('document') ||
          q.contains('file') ||
          q.contains('passport') ||
          q.contains('qid')) {
        return 'PERSONAL DOCUMENT VAULT & AI STUDIO:\n1. Private Vault: Store personal IDs, QID/passport renewal notes, receipts, and personal records safely offline.\n2. AI Document Studio: Draft letters, CVs, personal budgets, and export clean PDF or DOCX files anytime.\n3. Renewal Reminders: Add expiry dates to your Unified Agenda so you get alerted before documents expire.';
      }
      if (q.contains('offline') ||
          q.contains('sync') ||
          q.contains('internet')) {
        return 'HOW YOUR PERSONAL ACCOUNT WORKS OFFLINE & ONLINE:\n1. Instant Offline Access: All personal wallets, expenses, vault notes, and calendar reminders save immediately to local Hive storage with zero internet needed.\n2. Private Isolation: Your personal wallets and vault remain strictly separated from any business workspace.\n3. Upgrade Anytime: Tap "Start Business" in the header whenever you want to launch a company workspace.';
      }
      return 'PERSONAL WEALTH & PRODUCTIVITY SUMMARY (${store.activeBusiness.bossName}):\nActive Wallets:\n$walletLines\n\n$agendaBrief\n\n50/30/20 Personal Budget Guide:\n- 50% Essentials (housing, utilities, transport, food)\n- 30% Personal & Family Goals\n- 20% Emergency Fund & Savings Growth';
    }
    final biz = store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;

    if (q.contains('offline') ||
        q.contains('sync') ||
        q.contains('internet') ||
        q.contains('windows') ||
        q.contains('phone')) {
      return 'HOW TMG WORKS OFFLINE & ONLINE (WINDOWS & PHONE):\n'
          '1. 100% Offline Ready: Every POS sale, stock update, expense, and receipt saves immediately to local storage on your Windows PC (%APPDATA%\\TMG_Enterprise_Data) or Phone?zero internet required during daily sales.\n'
          '2. Automatic Reconnect Sync: Every 20 seconds, TMG checks connectivity and automatically syncs queued offline records to your cloud workspace once internet returns.\n'
          '3. Multi-Device Sync: Sales recorded on your shop Windows PC appear automatically on the Owner\'s Phone once both devices connect online.';
    }

    if (q.contains('explain the system') ||
        q.contains('how does tmg') ||
        q.contains('how do i use the system') ||
        q.contains('overview of the system') ||
        q.contains('help me')) {
      return 'COMPLETE TMG ENTERPRISE SYSTEM GUIDE (${config.title}):\n'
          '1. POS & Instant Receipts: Tap items or Scan Barcode, apply discounts, select Cash/Mobile Money/Card/Credit, and print thermal receipts or share via WhatsApp.\n'
          '2. Inventory & Expiry Control: Track live stock across branches with automatic low-stock and 30-day FEFO expiry alerts.\n'
          '3. Staff Roles & Security: Assign 4-digit PINs for Cashiers and Supervisors with strict branch and profit-margin privacy.\n'
          '4. Power BI & Executive Exports: Monitor Health Score, Gross Sales, COGS, and True Net Profit, and export Excel (.xlsx), PDF, CSV, DOCX, or WhatsApp summaries.\n'
          '5. Supplier Hub & Certified Marketplace: Manage purchase orders with 4-digit OTP delivery verification and plug in certified business connectors.';
    }

    // =========================================================================
    // 1. WORKER / CASHIER ROLE (Strictly branch-scoped \u2014 zero profit/cost leaks)
    // =========================================================================
    if (role == 'WORKER') {
      final branchId = store.loggedInBranchId ?? biz.branches.first.id;
      final branch = biz.branches.firstWhere(
        (b) => b.id == branchId,
        orElse: () => biz.branches.first,
      );
      final branchItems = store.itemsForBranch(branch.id);

      if (q.contains('scan') ||
          q.contains('barcode') ||
          q.contains('custom') ||
          q.contains('pos')) {
        return 'HOW TO SELL IN WORKER POS (${branch.name}):\n'
            '1. Tap an item card directly from your branch list, OR tap "SCAN BARCODE" to scan with your phone camera or USB scanner.\n'
            '2. If a customer buys an unlisted item or custom service, tap "+ Quick Custom Sale", enter the name, price, and quantity, and add it to the cart.\n'
            '3. Use the + / - buttons in the Current POS Cart to adjust quantities before checkout.';
      }

      if (q.contains('discount') ||
          q.contains('promo') ||
          q.contains('payment') ||
          q.contains('momo') ||
          q.contains('credit')) {
        return 'HOW TO APPLY DISCOUNTS & PAYMENT METHODS:\n'
            '1. In the Current POS Cart card, enter the Discount value and choose either "${store.currencyCode}" (flat amount) or "% Off" (percentage).\n'
            '2. Select the customer\'s Payment Method chip: ${store.isGlobalMarket ? "Cash, PayPal, Stripe / Card, Bank Wire, or" : "Cash, MTN MoMo, Airtel Money, Bank / Card, or"} Credit / Pay Later.\n'
            '3. Note: For Credit / Pay Later sales, you MUST enter the Customer Name & Phone so the balance is tracked automatically.';
      }

      if (q.contains('receipt') ||
          q.contains('print') ||
          q.contains('whatsapp') ||
          q.contains('voice') ||
          q.contains('photo') ||
          q.contains('chat')) {
        return 'HOW TO PRINT RECEIPTS & MESSAGE OWNER:\n'
            '\u2022 Print / Share Receipt: Tap "COMPLETE SALE & GENERATE RECEIPT" to open the receipt preview, then tap "Print Receipt" (80mm Thermal or A4 PDF) or "WhatsApp". Tap the Receipt icon in the top bar anytime to reprint past receipts.\n'
            '\u2022 Multimedia Boss Chat: Scroll to "MESSAGE OWNER" at the bottom of Worker POS. You can send text, Camera/Gallery photos (e.g. damaged stock), PDFs, POS receipts, or 30-second Voice Notes.';
      }

      if (q.contains('close') ||
          q.contains('24h') ||
          q.contains('sunday') ||
          q.contains('holiday') ||
          q.contains('grey') ||
          q.contains('red')) {
        return '24-HOUR SHOP CLOSED RULE (AVOID RED AUDIT ALERTS):\n'
            '\u2022 If ${branch.name} is closed today (Sunday, Holiday, Stock Count, etc.), scroll to the bottom of Worker POS and tap "SHOP CLOSED TODAY (MUST TYPE REASON)".\n'
            '\u2022 Pick a reason and confirm within 24 hours so the day is marked GREY (Valid Closed) instead of RED (Missing / Unexplained).';
      }

      if (q.contains('low') || q.contains('stock') || q.contains('out')) {
        final low = branchItems
            .where((i) => i.trackStock && i.isLowStock)
            .toList();
        if (low.isEmpty) {
          return 'All tracked ${config.itemLabel.toLowerCase()}s in ${branch.name} have healthy stock levels right now!';
        }
        final list = low
            .map(
              (i) => '\u2022 ${i.name}: ${i.stockQty} ${config.unitLabel} left',
            )
            .join('\n');
        return 'LOW STOCK IN ${branch.name.toUpperCase()}:\n$list\n\nAction: Send a photo or message to Owner in Owner \u2194 Worker Chat so they can restock.';
      }

      if (q.contains('sold') || q.contains('top') || q.contains('best')) {
        final sold = branchItems.where((i) => i.unitsSold > 0).toList()
          ..sort((a, b) => b.unitsSold.compareTo(a.unitsSold));
        if (sold.isEmpty) {
          return 'No ${config.itemLabel.toLowerCase()} sales recorded yet in ${branch.name} today.';
        }
        final top = sold
            .take(4)
            .map(
              (i) =>
                  '\u2022 ${i.name}: ${i.unitsSold} ${config.unitLabel} sold',
            )
            .join('\n');
        return 'TOP-SELLING ${config.itemLabel.toUpperCase()}S IN ${branch.name.toUpperCase()}:\n$top';
      }

      if (q.contains('sector') ||
          q.contains('tip') ||
          q.contains('guide') ||
          q.contains('help')) {
        return _sectorWorkerGuide(biz.businessType, branch.name);
      }

      return 'WORKER POS QUICK GUIDE (${branch.name} \u2022 ${config.title}):\n'
          '\u2022 Sell Items: Tap items, scan barcodes, or use "+ Quick Custom Sale".\n'
          '\u2022 Checkout: Set Discounts (${store.currencyCode}/%), choose Payment Method (${store.isGlobalMarket ? "Cash, PayPal, Stripe/Card, Bank, Invoice" : "Cash, MTN MoMo, Airtel, Card, Credit"}), and print/share receipts.\n'
          '\u2022 End of Day: Enter Shift Expenses if any, or press "SHOP CLOSED TODAY" if closed.\n'
          '\u2022 Need Boss Help? Use "MESSAGE OWNER" for text, photos, files, or 30s voice notes.';
    }

    // =========================================================================
    // 2. TMG SUPER ADMIN ROLE (HQ Platform Operations & Client Fleet)
    // =========================================================================
    if (role == 'SUPERVISOR') {
      final items = store.catalogItems;
      if (q.contains('rate') ||
          q.contains('fast') ||
          q.contains('move') ||
          q.contains('sold') ||
          q.contains('top')) {
        final ranked = [...items]
          ..sort((a, b) => b.unitsSold.compareTo(a.unitsSold));
        if (ranked.isEmpty) {
          return 'GOODS MOVEMENT & TURNOVER RATE (${config.title}): No items recorded yet.';
        }
        final lines = ranked
            .take(6)
            .map((i) {
              final status = i.isOutOfStock
                  ? 'OUT OF STOCK'
                  : (i.isLowStock ? 'LOW STOCK' : 'HEALTHY');
              return '\u2022 ${i.name}: ${i.unitsSold} ${config.unitLabel} sold \u2022 ${i.stockQty} left [$status]';
            })
            .join('\n');
        return 'GOODS MOVEMENT & TURNOVER RATE (${config.title}):\n$lines\n\nTip: Restock fast-moving items before they hit reorder level.';
      }

      if (q.contains('expir') ||
          q.contains('low') ||
          q.contains('stock') ||
          q.contains('alert')) {
        final low = items.where((i) => i.trackStock && i.isLowStock).toList();
        final exp = items
            .where((i) => (i.daysUntilExpiry ?? 999) <= 30)
            .toList();
        return 'SUPERVISOR STOCK & EXPIRY WATCH (${config.title}):\n'
            '\u2022 Low/Out-of-Stock Items: ${low.length} (${low.isEmpty ? "None" : low.map((e) => "${e.name} [${e.stockQty} left]").join(", ")})\n'
            '\u2022 Expiring Within 30 Days: ${exp.length} (${exp.isEmpty ? "None" : exp.map((e) => "${e.name} [${e.daysUntilExpiry}d]").join(", ")})\n'
            '\u2022 Pending Worker Stock Requests: ${store.pendingStockRequestsForActiveBusiness.length}';
      }

      return 'SUPERVISOR OPERATIONS GUIDE (${config.title}):\n'
          '\u2022 Goods Rate & Stock Audit: Open "Stock & Expiry" to restock items (mandatory reason required) or fulfill Worker stock requests.\n'
          '\u2022 Branch Transfers: Move stock between branches atomically without exceeding source stock.\n'
          '\u2022 POS Approvals: Enter your 4-digit Supervisor PIN to approve high-value credit sales or large shift cash variances.';
    }

    if (role == 'SUPPLIER') {
      return 'SUPPLIER PORTAL QUICK GUIDE:\n'
          '\u2022 View & Confirm Orders: Open "My Orders" to inspect requested items, quantities, and delivery addresses.\n'
          '\u2022 Update Delivery Status: Tap an order to mark it Confirmed, In Transit, or Delivered.\n'
          '\u2022 Share Live GPS: Use the GPS button on an active delivery so the receiving branch sees your arrival.\n'
          '\u2022 Security PIN: Go to the "Profile" tab anytime to update your personal 6-digit Supplier PIN.';
    }

    if (role == 'ADMIN') {
      final clients = store.businesses;

      if (q.contains('register') ||
          q.contains('onboard') ||
          q.contains('new client') ||
          q.contains('add')) {
        return 'HOW TO ONBOARD A NEW CLIENT BUSINESS:\n'
            '1. In TMG Admin \u2192 "Client Fleet", tap "+ Register New Client".\n'
            '2. Enter the Owner Name, Phone, Business Sector (Retail, Pharmacy, Restaurant, Hardware, Service, or Custom), Subscription Package, and First Branch details.\n'
            '3. Tap "Create Client" \u2014 their isolated workspace is ready immediately, and they can sign in using their Phone + PIN (strong 4-digit PIN set during onboarding).';
      }

      if (q.contains('momo') ||
          q.contains('verify') ||
          q.contains('block') ||
          q.contains('unlock') ||
          q.contains('credit')) {
        return 'HOW TO VERIFY MOMO RECEIPTS & MANAGE SUSPENSIONS:\n'
            '1. Open TMG Admin \u2192 "MoMo & AI Fleet" to view the Global MoMo Receipts Queue.\n'
            '2. Match the MTN Transaction ID against your Merchant Mobile Money SMS, then tap "VERIFY" \u2014 the client\'s balance updates and any blocked shop unlocks automatically.\n'
            '3. You can also use "+100k Credit" or "Block / Unblock" directly on any client card in "Client Fleet".';
      }

      if (q.contains('price') ||
          q.contains('30') ||
          q.contains('gemini') ||
          q.contains('setting') ||
          q.contains('key')) {
        return 'HOW TO SEND 30-DAY PRICE NOTICES & CONFIGURE LIVE AI:\n'
            '\u2022 30-Day Price Notice: Tap "30d Price" on a client card in "Client Fleet" to post a mandatory 30-day advance subscription notice on their Executive Dashboard.\n'
            '\u2022 Live Gemini AI: Tap the Settings Gear (top right) \u2192 paste your Google Gemini API Key and tap "Save Key" to activate live conversational AI across all devices.';
      }

      if (q.contains('overdue') || q.contains('due') || q.contains('balance')) {
        final dueClients = clients
            .where((b) => b.balanceRemainingUGX > 0)
            .toList();
        if (dueClients.isEmpty) {
          return 'Zero overdue balances! All ${clients.length} registered clients are 100% paid up.';
        }
        final lines = dueClients
            .map(
              (b) =>
                  '\u2022 ${b.bossName} (${b.phone}): ${store.formatMoneyForCurrency(b.balanceRemainingUGX, b.currencyCode)} due (${b.graceDaysRemaining}d grace)',
            )
            .join('\n');
        return 'CLIENTS WITH BALANCE DUE (${store.formatMoney(store.totalBalanceDueUGX)} total):\n$lines';
      }

      if (q.contains('draft') ||
          q.contains('remind') ||
          q.contains('message')) {
        final dueClients = clients
            .where((b) => b.balanceRemainingUGX > 0)
            .toList();
        if (dueClients.isEmpty) {
          return 'ALL CLIENTS ARE PAID UP (0 UGX DUE): No renewal reminders needed right now.';
        }
        final drafts = dueClients
            .map((b) {
              final statusNote = b.amountPaidUGX == 0
                  ? 'Trial (${b.trialDaysLeft}d left)'
                  : 'Balance Due: ${store.formatMoneyForCurrency(b.balanceRemainingUGX, b.currencyCode)}';
              return 'TO: ${b.bossName} (${b.phone}) \u2022 ${b.planName} [$statusNote]\n'
                  '"Hello ${b.bossName}, your TMG ${b.planName} has a balance of ${store.formatMoneyForCurrency(b.balanceRemainingUGX, b.currencyCode)}. Please pay via MTN MoMo and submit your Transaction ID inside the app to keep your business active. Thank you for choosing TMG Business Suite!"';
            })
            .join('\n\n');
        return 'PERSONALIZED MOMO REMINDERS (${dueClients.length} CLIENT(S) DUE):\n\n$drafts';
      }

      final fleetInsights = TmgAiAnalyst.analyzePlatformFleet(clients);
      return 'TMG PLATFORM FLEET SUMMARY:\n'
          '\u2022 Active Clients: ${clients.length}\n'
          '\u2022 Total Collected: ${store.formatMoney(store.totalCollectedUGX)}\n'
          '\u2022 Total Balance Due: ${store.formatMoney(store.totalBalanceDueUGX)}\n'
          '\u2022 Pending MoMo Receipts: ${store.totalPendingMoMoCount}\n\n'
          '${fleetInsights.map((i) => "\u2022 ${i.title}: ${i.recommendedAction}").join("\n")}';
    }

    // =========================================================================
    // 3. BOSS / OWNER ROLE (Sector Mastery, Power BI, Staff PINs & Live KPIs)
    // =========================================================================
    if (q.contains('sector') ||
        q.contains('how do i use') ||
        q.contains('feature') ||
        q.contains('guide') ||
        q.contains('setup')) {
      return _sectorBossGuide(biz.businessType, config);
    }

    if (q.contains('power bi') ||
        q.contains('chart') ||
        q.contains('export') ||
        q.contains('pdf') ||
        q.contains('excel') ||
        q.contains('report')) {
      return 'HOW TO USE POWER BI & CONSULTING REPORTS:\n'
          '1. In Dashboard \u2192 "Overview & BI", switch between 5 live views inside Power BI:\n'
          '   \u2022 Sales vs Expenses (DAY/WEEK/MONTH/YEAR double bars)\n'
          '   \u2022 Payment Channels (Cash, MTN MoMo, Airtel Money, Card, Credit %)\n'
          '   \u2022 Branch Ranking (compares net profit across all branches)\n'
          '   \u2022 Top ${config.itemLabel}s (highest revenue & unit margin)\n'
          '   \u2022 AI Advisor (0-100 Business Health Score & 30-day forecast)\n'
          '2. Tap "WhatsApp", "PDF Report", or "Excel (.xlsx)" below the chart to share or download audited reports anytime.';
    }

    if (q.contains('worker') ||
        q.contains('pin') ||
        q.contains('fire') ||
        q.contains('hire') ||
        q.contains('staff') ||
        q.contains('branch')) {
      if (q.contains('perform') || q.contains('best') || q.contains('rank')) {
        final lines = biz.branches
            .map((br) {
              final sales = store.records
                  .where((r) => r.branchId == br.id && !r.isClosedDay)
                  .fold<double>(0.0, (s, r) => s + r.totalSalesUGX);
              return '\u2022 ${br.name}: ${store.formatMoney(sales)} sales';
            })
            .join('\n');
        return 'BRANCH PERFORMANCE BREAKDOWN:\n$lines\n\nTip: Tap "Branch Ranking" inside Power BI to compare Net Profit after expenses.';
      }
      return 'HOW TO MANAGE BRANCHES & STAFF PIN SECURITY (OWNER ONLY):\n'
          '\u2022 Hire Worker: Open Dashboard \u2192 "Branches & Team" \u2192 tap "+ Hire Worker", pick their branch, and assign a 4-digit PIN.\n'
          '\u2022 Change PIN / Replace Dismissed Worker: Tap "Change PIN / Replace" next to any worker to enter a new name and 4-digit PIN. Their old PIN stops working immediately.\n'
          '\u2022 Fire / Revoke Access: Tap the red person-remove icon next to a worker to revoke their POS access instantly.\n'
          '\u2022 Change Your Owner PIN: Tap the Settings Gear (top right) \u2192 enter a new 4-digit Boss PIN.';
    }

    if (q.contains('expir') || q.contains('stock') || q.contains('dead')) {
      final low = store.catalogItems
          .where((i) => i.trackStock && i.isLowStock)
          .toList();
      final exp = store.catalogItems
          .where((i) => (i.daysUntilExpiry ?? 999) <= 30)
          .toList();
      return 'INVENTORY & EXPIRY AUDIT (${config.title}):\n'
          '\u2022 Low/Out-of-Stock ${config.itemLabel}s: ${low.length} (${low.map((e) => e.name).join(", ")})\n'
          '\u2022 Expiring Within 30 Days: ${exp.length} (${exp.map((e) => "${e.name} [${e.daysUntilExpiry}d]").join(", ")})\n'
          '\u2022 Outstanding Customer Credit: ${store.formatMoney(store.totalCreditOutstandingUGX)}\n\n'
          'Tip: Open the "Stock & Expiry" bottom tab to add items, scan new barcodes, or restock.';
    }

    if (q.contains('pin') ||
        q.contains('password') ||
        q.contains('forgot') ||
        q.contains('login')) {
      return 'LOGIN, PIN & PASSWORD HELP:\n'
          '1. Business Owner: Sign in using your registered Email or Phone Number and Password. Use "Forgot Password" on the login screen to reset via email.\n'
          '2. Staff & Suppliers: Cashiers use a 4-digit PIN, Supervisors use a 5-digit PIN, and Suppliers use a 6-digit PIN.\n'
          '3. Resetting Staff PINs: Open Boss Dashboard -> Staff & Roles -> tap the staff member to issue a new PIN immediately.';
    }

    final report = TmgAiAnalyst.analyzeBusiness(
      business: biz,
      records: store.records,
      items: store.catalogItems,
      receipts: store.receipts,
      customers: store.customers,
    );
    return 'AI HEALTH SCORE: ${report.healthScore}/100 (${report.healthLabel})\n'
        '${report.executiveSummary}\n\n'
        'TOP AI RECOMMENDATIONS:\n'
        '${report.insights.map((i) => "\u2022 ${i.title}: ${i.recommendedAction}").join("\n")}';
  }

  static String _sectorWorkerGuide(BusinessType type, String branchName) {
    return switch (type) {
      BusinessType.pharmacy =>
        'PHARMACY & CLINIC POS TIPS ($branchName):\n'
            '\u2022 Always check expiry dates on strips/bottles and dispense nearest-expiry stock first (FEFO).\n'
            '\u2022 Reconcile controlled medicines daily at shift handover.\n'
            '\u2022 Use Barcode Scan for boxed drugs or tap medicine cards directly.\n'
            '\u2022 If a patient or clinic takes medicine on credit, select "Credit / Pay Later" and record their full name & phone.',
      BusinessType.restaurant =>
        'RESTAURANT, CAFE & BAR POS TIPS ($branchName):\n'
            '\u2022 Menu items and drinks ring up rapidly during peak lunch/dinner rush without stock-blocking delays.\n'
            '\u2022 Monitor food waste and voided orders daily to prevent kitchen/bar profit leakage.\n'
            '\u2022 Use "+ Quick Custom Sale" for special kitchen platters or event catering.\n'
            '\u2022 Record kitchen/bar daily expenses (charcoal, ice, gas) in "Shift Expenses" at checkout.',
      BusinessType.hardware =>
        'HARDWARE & WHOLESALE POS TIPS ($branchName):\n'
            '\u2022 Use the quantity + button for bulk bags of cement, pipes, or timber.\n'
            '\u2022 Track contractor projects separately when recording "Credit / Pay Later" accounts.\n'
            '\u2022 Print or WhatsApp itemized receipts immediately for gate verification.',
      BusinessType.service =>
        'SERVICE (SALON, GARAGE, STUDIO) POS TIPS ($branchName):\n'
            '\u2022 Select services directly from your branch menu or use "+ Quick Custom Sale" for custom repair/styling jobs.\n'
            '\u2022 Always enter the client\'s Name & Phone at checkout to build your repeat-client loyalty list.',
      BusinessType.water =>
        'WATER UTILITY & FIELD COLLECTOR GUIDE ($branchName):\n'
            '\u2022 Open Water Operations \u2192 "Meter Readings" to enter current customer meter readings; TMG computes consumption & arrears automatically.\n'
            '\u2022 Record field payments via Cash, MTN MoMo, Airtel Money, or Card and send instant WhatsApp/SMS receipts.\n'
            '\u2022 Log burst pipes or meter faults in "Repair Tickets" with GPS coordinates.',
      BusinessType.logistics =>
        'HOW TO MASTER TMG FOR LOGISTICS & FLEET:\n'
            '1. Trip & Waybill Tracking: Log each consignment and delivery route under Operations.\n'
            '2. Fuel & Maintenance Variance: Record fuel and repair expenses per shift to see true net profit per vehicle.\n'
            '3. Client Statements: Issue instant PDF waybills and consolidated freight invoices.',
      _ =>
        'CUSTOM ENTERPRISE POS TIPS ($branchName):\n'
            '\u2022 Scan barcodes or tap configured items for fast checkout and watch Low-Stock alerts.\n'
            '\u2022 Capture customer details on credit orders and issue digital/printed receipts.',
    };
  }

  static String _sectorBossGuide(BusinessType type, BusinessTypeConfig config) {
    return switch (type) {
      BusinessType.pharmacy =>
        'HOW TO MASTER TMG FOR PHARMACY / CLINIC:\n'
            '1. Batch, Expiry & Controlled Stock: Log Batch Numbers and Expiry Dates in "Stock & Expiry" and reconcile controlled medicines daily.\n'
            '2. FEFO Dispensing: Message cashiers via Owner \u2194 Worker Chat to push near-expiry strips first.\n'
            '3. Net Margin Control: Track wholesale cost vs. dispensing price in Power BI \u2192 Top Medicine / Items.',
      BusinessType.restaurant =>
        'HOW TO MASTER TMG FOR RESTAURANT / CAFE / BAR:\n'
            '1. Fast Menu & Bar POS: Add meals and drinks in "Stock & Expiry" (leave Track Stock OFF for cooked meals, ON for bottled bar drinks).\n'
            '2. Food-Cost & Waste Control: Monitor food waste, voided orders, and daily kitchen purchases in "Shift Expenses" so AI Advisor tracks food costs.\n'
            '3. Peak Hour Staffing: Use Power BI \u2192 DAY view to schedule staff for peak meal/bar hours.',
      BusinessType.hardware =>
        'HOW TO MASTER TMG FOR HARDWARE / WHOLESALE:\n'
            '1. Bulk Units & Margins: Track bags, meters, and pieces with exact wholesale cost prices in "Stock & Expiry".\n'
            '2. Project-Level Contractor Credit: Track contractor projects separately in "Receipts & Customers" to monitor unpaid balances.\n'
            '3. Gate Receipts: Workers print 80mm thermal receipts or share PDF receipts via WhatsApp.',
      BusinessType.service =>
        'HOW TO MASTER TMG FOR SERVICE (SALON, GARAGE, STUDIO):\n'
            '1. Service Menu: Add your services in "Stock & Expiry" with Track Stock OFF.\n'
            '2. Repeat Client Retention: Require staff to capture customer phone numbers at checkout, then view repeat visits in "Receipts & Customers".\n'
            '3. Peak Days: Check Power BI \u2192 WEEK view to schedule extra staff on your busiest days.',
      BusinessType.water =>
        'HOW TO MASTER TMG FOR WATER UTILITY COMPANY:\n'
            '1. Zone & Meter Management: Register customers by Zone with initial meter readings in Water Operations.\n'
            '2. Billing & Arrears Collection: Field collectors log monthly readings and MoMo/Cash payments offline; arrears update automatically.\n'
            '3. Non-Revenue Water & Repairs: Track leaks and field repair tickets with GPS pins and material costs.',
      BusinessType.logistics =>
        'HOW TO MASTER TMG FOR LOGISTICS & FLEET:\n'
            '1. Trip & Waybill Tracking: Log each consignment and delivery route under Operations.\n'
            '2. Fuel & Maintenance Variance: Record fuel and repair expenses per shift to see true net profit per vehicle.\n'
            '3. Client Statements: Issue instant PDF waybills and consolidated freight invoices.',
      _ =>
        'HOW TO MASTER TMG FOR ${config.title.toUpperCase()}:\n'
            '1. Custom Catalog & Workflows: Configure your items/services in "Stock & Expiry" with exact unit costs and prices.\n'
            '2. Team & Branch Permissions: Assign role-isolated PINs in "Branches & Team" and enforce shift closing.\n'
            '3. Power BI & AI: Track Net Profit, Cashflow, and export PDF/Excel reports anytime.',
    };
  }

  /// Classifies user intent so system walkthroughs stay crisp while business/delivery queries get full consulting rigor
  static String classifyQueryIntent(String question) {
    final q = question.toLowerCase().trim();
    final isHowTo =
        q.startsWith('how do i') ||
        q.startsWith('how to') ||
        q.startsWith('where do i') ||
        q.startsWith('where is') ||
        q.contains('tutorial') ||
        q.contains('guide') ||
        q.contains('change pin') ||
        q.contains('fire a worker') ||
        q.contains('hire') ||
        q.contains('reset pin') ||
        q.contains('barcode') ||
        q.contains('print receipt') ||
        q.contains('close shop');
    if (isHowTo) return 'system_walkthrough';
    final isDeliveryOrOps =
        q.contains('deliver') ||
        q.contains('supplier') ||
        q.contains('gps') ||
        q.contains('dispatch') ||
        q.contains('purchase order') ||
        q.contains('transfer') ||
        q.contains('restock');
    if (isDeliveryOrOps) return 'delivery_operations';
    return 'executive_consulting';
  }

  /// Smart UI-facing formatter: crisp walkthroughs for system how-tos, full consulting analysis for business strategy
  static String formatAdaptiveReply({
    required TmgStore store,
    required String question,
    required String rawAnswer,
  }) {
    final intent = classifyQueryIntent(question);
    if (intent == 'system_walkthrough') {
      return '$rawAnswer\n\n'
          '### Consulting Pro-Tip\n'
          '- Rotate staff 4-digit PINs immediately upon role changes or dismissals to maintain strict POS audit integrity.';
    }
    if (intent == 'delivery_operations') {
      final biz = store.activeBusiness;
      return '### 1. Delivery & Operations Execution\n'
          '$rawAnswer\n\n'
          '### 2. Live Workspace & Supply Chain Guardrail\n'
          '- Active Branches: ${biz.branches.length} | Currency: ${biz.currencyCode}.\n'
          '- Always verify stock quantities upon receipt and confirm 4-digit OTP / GPS handoffs to prevent shrinkage.';
    }
    return formatExecutiveStandard(store: store, rawAnswer: rawAnswer);
  }

  static String formatExecutiveStandard({
    required TmgStore store,
    required String rawAnswer,
  }) {
    final role = store.currentUserRole ?? 'BOSS';
    final biz = store.activeBusiness;
    final sector = biz.businessType;
    final learned = AiWorkspaceMemoryEngine.buildAdaptiveContextSummary(
      store.activeBusinessId,
      role,
    );

    // Strict RBAC isolation for Cashier (WORKER) & Supplier: zero margin %, zero cross-branch data, zero owner KPIs
    if (role == 'WORKER') {
      final branchId = store.loggedInBranchId ?? biz.branches.first.id;
      final branch = biz.branches.firstWhere(
        (b) => b.id == branchId,
        orElse: () => biz.branches.first,
      );
      final branchLowCount = store
          .itemsForBranch(branch.id)
          .where((i) => i.trackStock && i.isLowStock)
          .length;
      return '### 1. Cashier POS Guidance (${branch.name})\n'
          '$rawAnswer\n\n'
          '### 2. Branch Shift Context\n'
          '- Active Branch: ${branch.name} | Currency: ${store.currencyCode} | Branch Low-Stock Items: $branchLowCount.\n'
          '${learned.isNotEmpty ? '- $learned\n' : ''}'
          '\n### 3. Role & Security Guardrail\n'
          '- Branch-scoped POS operations only; company profit margins, wholesale costs, and other branches are protected.';
    }

    if (role == 'SUPPLIER') {
      return '### 1. Supplier Fulfillment Guidance\n'
          '$rawAnswer\n\n'
          '### 2. Delivery & Handover Standard\n'
          '- Update order status (Pending -> On The Way -> Delivered), share live GPS pin, and verify 4-digit customer OTP.\n'
          '\n### 3. Role & Security Guardrail\n'
          '- Supplier-scoped fulfillment only; client profit margins and internal balances remain protected.';
    }

    final playbook = AiWorkspaceMemoryEngine.sectorPlaybook(sector);
    final report = TmgAiAnalyst.analyzeBusiness(
      business: biz,
      records: store.records,
      items: store.catalogItems,
      receipts: store.receipts,
      customers: store.customers,
    );
    final bench = AiWorkspaceMemoryEngine.evaluateBenchmarksAndPrediction(
      store: store,
      report: report,
    );
    final guardrail = switch (role) {
      'SUPERVISOR' => 'Role Guardrail (Supervisor): Branch stock velocity, expiry & transfer controls active.',
      'ADMIN' => 'Role Guardrail (Super Admin): Aggregate fleet governance & privacy-safe telemetry active.',
      _ => 'Role Guardrail (Executive Owner): Full P&L, tax reconciliation & multi-branch analytics active.',
    };
    final evidenceLine = role == 'SUPERVISOR'
        ? 'Operational Stock & Expiry Monitoring Active across ${biz.branches.length} branch(es).'
        : 'Health ${report.healthScore}/100 (30d Forecast: ${bench['predictedHealthScore30d']}/100) | Net Margin ${bench['clientNetMarginPercent']}% vs Industry Median ${bench['industryMedianMarginPercent']}%.';
    return '### 1. Situation & Executive Summary\n'
        '$rawAnswer\n\n'
        '### 2. Evidence & Industry Benchmark\n'
        '- $evidenceLine\n'
        '${role == 'BOSS' || role == 'ADMIN' ? '- ${bench['benchmarkVerdict']}\n' : ''}'
        '- $playbook\n'
        '${learned.isNotEmpty ? '- $learned\n' : ''}'
        '\n### 3. Expected Outcome & Compliance Guardrail\n'
        '- Expected Outcome: Higher operational discipline, faster stock velocity, and proactive risk prevention aligned to your stated goals.\n'
        '- $guardrail';
  }
}
