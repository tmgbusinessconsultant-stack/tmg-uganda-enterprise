import 'package:firebase_core/firebase_core.dart';
import 'tmg_ai_gateway_client.dart';
import '../../core/config/market_config.dart';

enum AiToolCategory {
  strategy('Strategy & Growth'),
  operations('Operations & Legal'),
  career('Career & Docs');

  final String label;
  const AiToolCategory(this.label);
}

class AiToolDefinition {
  final int number;
  final String slug;
  final AiToolCategory category;
  final String title;
  final String promptHint;
  final String description;
  final String systemPrompt;

  const AiToolDefinition({
    required this.number,
    required this.slug,
    required this.category,
    required this.title,
    required this.promptHint,
    required this.description,
    required this.systemPrompt,
  });
}

class AiToolExecutionResult {
  final String slug;
  final String title;
  final String output;
  final bool usedLiveGemini;

  const AiToolExecutionResult({
    required this.slug,
    required this.title,
    required this.output,
    required this.usedLiveGemini,
  });
}

class TmgAiToolsEngine {
  static const List<AiToolDefinition> allNineTools = [
    // CATEGORY 1: STRATEGY & GROWTH (3 TOOLS)
    AiToolDefinition(
      number: 1,
      slug: 'business-plan',
      category: AiToolCategory.strategy,
      title: 'AI Business Plan Generator',
      promptHint:
          'Enter business concept, target city/country, and startup budget...',
      description: 'Bank-ready executive summary, market sizing, SWOT, and 3-year financial model.',
      systemPrompt: 'You are TMG Senior Business Plan Architect. Generate a bank-ready Business Plan with: 1) Executive Summary, 2) Market Opportunity & Customer Segments, 3) Revenue Model & Pricing, 4) Operations & Go-To-Market Plan, 5) SWOT Matrix, and 6) 3-Year Financial Projections.',
    ),
    AiToolDefinition(
      number: 2,
      slug: 'proposal-packs',
      category: AiToolCategory.strategy,
      title: 'Client Consulting Proposal Builder',
      promptHint:
          'Enter client name, project scope, timeline, and fee budget...',
      description: 'High-converting B2B consulting proposal with scope, milestones, and payment schedule.',
      systemPrompt: 'You are TMG Enterprise Proposal Strategist. Draft a persuasive B2B Consulting Proposal with: Client Challenge, Proposed Solution, Phase-by-Phase Deliverables & Timeline, Investment & Milestone Split, and Acceptance Next Steps.',
    ),
    AiToolDefinition(
      number: 3,
      slug: 'productivity-planner',
      category: AiToolCategory.strategy,
      title: '90-Day Executive OKR Planner',
      promptHint:
          'List your top 3 business or team goals for the next 90 days...',
      description: '30/60/90-day execution roadmap with weekly KPIs and delegation priorities.',
      systemPrompt: 'You are TMG Executive Execution & OKR Coach. Build a structured 90-Day Execution Plan divided into Days 1-30 (Foundation), Days 31-60 (Scale), and Days 61-90 (Optimization) with measurable weekly KPIs.',
    ),

    // CATEGORY 2: OPERATIONS & LEGAL (3 TOOLS)
    AiToolDefinition(
      number: 4,
      slug: 'sop-builder',
      category: AiToolCategory.operations,
      title: 'SOP & Workflow Builder',
      promptHint: 'Describe the workflow (e.g. Daily POS Closing, Stock Audit, Staff Onboarding)...',
      description: 'Audit-ready Standard Operating Procedures with step-by-step checklists & controls.',
      systemPrompt: 'You are TMG Operations & SOP Engineer. Create a clear Standard Operating Procedure (SOP) with: Purpose & Scope, Responsible Roles, Step-by-Step Execution Checklist, Fraud/Quality Controls, and Escalation Protocol.',
    ),
    AiToolDefinition(
      number: 5,
      slug: 'business-contracts',
      category: AiToolCategory.operations,
      title: 'Commercial Contract & NDA Drafter',
      promptHint: 'Specify contract type (NDA, Service Agreement, Supplier Contract, Employment)...',

      description: 'Structured commercial agreements and NDAs ready for legal counsel review.',
      systemPrompt: 'You are TMG Commercial Contract Specialist. Draft a numbered commercial agreement covering: Parties & Purpose, Scope of Work, Payment Terms, Confidentiality & IP, Term & Termination, Dispute Resolution, and Signature Blocks.',
    ),
    AiToolDefinition(
      number: 6,
      slug: 'policy-risk-suite',
      category: AiToolCategory.operations,
      title: 'Company Policy & Risk Register',
      promptHint: 'Enter policy or risk focus (HR Handbook, Data Security, Cash Controls, Branch Risk)...',
      description: 'Enforceable company policies paired with a severity-scored risk mitigation matrix.',
      systemPrompt: 'You are TMG Governance, Policy & Risk Advisor. Draft an actionable Company Policy followed by a Risk Register Matrix (Threat, Likelihood/Impact Rating, Preventive Control, Contingency Plan, and Owner).',
    ),
    // CATEGORY 3: CAREER & DOCUMENT INTELLIGENCE (3 TOOLS)
    AiToolDefinition(
      number: 7,
      slug: 'cv-builder',
      category: AiToolCategory.career,
      title: 'Executive CV Builder (ATS)',
      promptHint: 'Enter target job role, years of experience, industry, and top achievements...',
      description: 'ATS-optimized international CV formatted for GCC, US, UK & East Africa employers.',
      systemPrompt: 'You are TMG International Executive CV Writer. Create a clean, ATS-optimized CV featuring: Executive Profile, Core Competencies, Quantified Career Achievements, Education, and Certifications.',
    ),
    AiToolDefinition(
      number: 8,
      slug: 'cover-letter',
      category: AiToolCategory.career,
      title: 'Executive Cover Letter Pro',
      promptHint: 'Enter target role, hiring company, and your 2 strongest career wins...',
      description: 'Tailored, persuasive cover letter aligning your impact with employer priorities.',
      systemPrompt: 'You are TMG Executive Career Writer. Draft a polished, compelling cover letter tailored to the target company and role, highlighting measurable leadership and commercial impact.',
    ),
    AiToolDefinition(
      number: 9,
      slug: 'document-review',
      category: AiToolCategory.career,
      title: 'AI Document Review & Compliance Auditor',
      promptHint: 'Paste any contract clause, proposal, or business draft to audit & improve...',
      description: 'Scores your document (/100), flags blind spots & risks, and rewrites weak sections.',
      systemPrompt: 'You are TMG Senior Document & Compliance Auditor. Audit the submitted text and output: 1) Executive Quality Score (/100), 2) Key Strengths, 3) Red Flags & Missing Clauses, and 4) Rewritten Improved Text.',
    ),
    AiToolDefinition(
      number: 10,
      slug: 'company-policies',
      category: AiToolCategory.operations,
      title: 'Company Policy & HR Handbook',
      promptHint: 'Enter policy topic (Employee Handbook, Leave & Attendance, Cash Control, IT Security)...',
      description: 'Enforceable company policies, HR conduct rules, and approval thresholds.',
      systemPrompt: 'You are TMG HR & Corporate Policy Architect. Draft an enforceable Company Policy & Employee Handbook section covering: Policy Purpose & Scope, Mandatory Rules & Approval Thresholds, Compliance Responsibilities, and Disciplinary & Escalation Procedures.',
    ),
    AiToolDefinition(
      number: 11,
      slug: 'risk-management',
      category: AiToolCategory.operations,
      title: 'Enterprise Risk & Audit Matrix',
      promptHint: 'Describe your business sector, branches, or operational risks to assess...',
      description: 'Severity-scored operational, financial, and compliance risk register with controls.',
      systemPrompt: 'You are TMG Enterprise Risk & Internal Audit Director. Build a structured Risk Register Matrix covering Operational, Financial/Cash, Supply Chain, and Regulatory Risks with Likelihood/Impact ratings, Preventive Controls, and Contingency Plans.',
    ),
    AiToolDefinition(
      number: 12,
      slug: 'business-assistant',
      category: AiToolCategory.strategy,
      title: 'Executive AI Business Advisor',
      promptHint: 'Ask any strategic, pricing, hiring, branch expansion, or cashflow question...',
      description: 'On-demand executive advisor trained on TMG consulting & operational frameworks.',
      systemPrompt: 'You are TMG Senior Managing Partner & Business Advisor. Provide clear, actionable executive recommendations with: 1) Strategic Diagnosis, 2) Top 3 Immediate Actions (Next 14 Days), 3) Financial & Margin Impact, and 4) Key Risks to Watch.',
    ),
  ];
  static AiToolDefinition bySlug(String slug) {
    return allNineTools.firstWhere(
      (t) => t.slug == slug,
      orElse: () => allNineTools.first,
    );
  }

  static Future<AiToolExecutionResult> generate({
    required String slug,
    required String userInput,
    required MarketConfig marketConfig,
    String geminiApiKey = '',
    String businessId = 'default_tenant',
    String adminPin = '',
    String workspaceRole = 'BOSS',
  }) async {
    final tool = bySlug(slug);
    final cleanInput = userInput.trim();
    if (cleanInput.isEmpty) {
      throw ArgumentError('Please enter your brief before generating.');
    }
    final cleanBizId = businessId.trim().isEmpty ? 'default_tenant' : businessId.trim();
    final cleanRole = workspaceRole.trim().isEmpty ? 'BOSS' : workspaceRole.trim().toUpperCase();
    final fallbackBearer = adminPin.trim().isNotEmpty
        ? adminPin.trim()
        : 'tmg-session:$cleanBizId:$cleanRole';
    if (Firebase.apps.isNotEmpty || TmgAiGatewayClient.httpClientOverride != null) {
    try {
      final text = await TmgAiGatewayClient.generateText(
        businessId: cleanBizId,
        model: 'gemini-2.5-flash',
        prompt: cleanInput,
        adminPin: fallbackBearer,
        workspaceRole: cleanRole,
        systemInstruction:
            '${tool.systemPrompt} Region: ${marketConfig.regionLabel} (${marketConfig.currencyCode}), HQ: ${marketConfig.hqLocationLabel}.',
        timeout: const Duration(seconds: 65),
      );
      if (text != null && text.isNotEmpty && !text.startsWith('TMG AI') && !text.contains('Offline mode')) {
        return AiToolExecutionResult(
          slug: tool.slug,
          title: tool.title,
          output: text,
          usedLiveGemini: true,
        );
      }
    } catch (_) {
      // Instant zero-crash fallback to structured offline deliverable
    }
    }
    return AiToolExecutionResult(
      slug: tool.slug,
      title: tool.title,
      output: _offlineDeliverable(
        tool: tool,
        input: cleanInput,
        marketConfig: marketConfig,
      ),
      usedLiveGemini: false,
    );
  }

  static String _offlineDeliverable({
    required AiToolDefinition tool,
    required String input,
    required MarketConfig marketConfig,
  }) {
    final ccy = marketConfig.currencyCode;
    final region = marketConfig.regionLabel;
    final revSample = marketConfig.isGlobal
        ? r'$22,000 / mo'
        : '55,000,000 UGX / mo';
    final costSample = marketConfig.isGlobal
        ? r'$10,500 / mo'
        : '26,000,000 UGX / mo';
    switch (tool.slug) {
      case 'business-plan':
        return '''

EXECUTIVE BUSINESS PLAN ($region \u2022 $ccy)

Prepared by TMG Business Consulting (${marketConfig.hqLocationLabel})

1. VENTURE CONCEPT & VALUE PROPOSITION

\u2022 Client Brief: $input
\u2022 Strategic Positioning: Fast-execution, digitally controlled enterprise delivering measurable quality and transparent pricing across $region.

2. TARGET MARKET & MONETIZATION ($ccy)

\u2022 Primary Buyers: Direct retail consumers and recurring B2B corporate accounts.
\u2022 Payment Channels: ${marketConfig.paymentMethodsLabel} ($ccy).

3. 3-YEAR FINANCIAL PROJECTIONS ($ccy)

\u2022 Year 1 Target Run-Rate: $revSample Revenue | $costSample Direct Cost & OpEx | ~52% Gross Margin.
\u2022 Year 2 Scale-Up: +60% top-line growth through multi-branch replication and B2B retainers.
\u2022 Year 3 Enterprise Maturity: Automated inventory replenishment, Power BI analytics & regional expansion.

4. SWOT & GOVERNANCE CONTROLS

\u2022 Strengths: Lean digital operations, real-time POS & stock visibility, rapid fulfillment.
\u2022 Risk Controls: Daily shift reconciliation, reorder-point alerts, and dual-approval expense thresholds.
''';
      case 'proposal-packs':
        return '''

B2B CONSULTING & PROJECT PROPOSAL ($ccy)

Prepared by TMG Business Consulting (${marketConfig.hqLocationLabel})

1. EXECUTIVE UNDERSTANDING

Scope Brief: $input

2. PHASED DELIVERY ROADMAP

\u2022 Phase 1 (Week 1): Discovery Audit, Stakeholder Alignment & Baseline KPI Definition.
\u2022 Phase 2 (Weeks 2-3): Solution Engineering, Configuration & Quality Assurance Testing.
\u2022 Phase 3 (Week 4): Team Training, Production Go-Live & 30-Day Executive Support.

3. COMMERCIAL TERMS ($ccy)

\u2022 Currency & Settlement: $ccy via ${marketConfig.paymentMethodsLabel}.
\u2022 Milestone Schedule: 50% Upon Mobilization \u2022 50% Upon Final Deliverable Acceptance.
''';
      case 'productivity-planner':
        return '''

90-DAY EXECUTIVE OKR & EXECUTION PLAN ($region)

TMG Performance & Strategy Advisory

PRIMARY 90-DAY MANDATE

Focus: $input

30 / 60 / 90-DAY MILESTONES

\u2022 Days 1-30 (Foundation): Eliminate operational bottlenecks, establish weekly KPI scorecard in $ccy, and standardize daily SOPs.
\u2022 Days 31-60 (Acceleration): Delegate recurring tasks to branch/team leads and run weekly Friday performance reviews.
\u2022 Days 61-90 (Optimization): Scale top-performing revenue channels and lock next-quarter expansion targets.
''';
      case 'sop-builder':
        return '''

STANDARD OPERATING PROCEDURE (SOP)

TMG Operations Excellence Framework

1. WORKFLOW SCOPE

Process: $input

2. ACCOUNTABILITY

\u2022 Branch / Department Supervisor: Verifies checklist completion and approves exceptions.
\u2022 Operator / Staff Member: Executes steps 1-5 accurately and logs every transaction in real time.

3. MANDATORY EXECUTION CHECKLIST

[ ] Step 1: Verify opening readiness, system login, and opening cash/inventory count.
[ ] Step 2: Execute customer or operational workflow according to documented quality standards.
[ ] Step 3: Issue official digital/printed receipt or confirmation record in $ccy.
[ ] Step 4: Escalate any variance, damaged goods, or system exception immediately to Supervisor.
[ ] Step 5: Complete end-of-shift reconciliation and lock daily audit report.
''';
      case 'business-contracts':
        return '''

COMMERCIAL SERVICE & CONFIDENTIALITY AGREEMENT ($ccy)

Drafted by TMG Commercial Ops \u2022 Subject to Final Legal Counsel Review
1. PARTIES & PURPOSE
This Agreement governs the commercial engagement described as: "$input".
2. SCOPE OF SERVICES & DELIVERABLES
Service Provider shall deliver all agreed milestones professionally and within documented timelines.
3. FEES & PAYMENT TERMS ($ccy)
All fees are payable in $ccy via ${marketConfig.paymentMethodsLabel} within 14 calendar days of invoice date.
4. CONFIDENTIALITY & INTELLECTUAL PROPERTY
Both parties shall protect confidential information for 3 years. Upon full payment, Client receives full ownership/license of final deliverables.
5. TERMINATION & GOVERNING LAW
Either party may terminate upon 14 days written notice for uncured breach. Governed by applicable commercial laws in $region.
''';
      case 'company-policies':
        return '''
COMPANY POLICY & HR GOVERNANCE HANDBOOK ($region)
Prepared by TMG Corporate Governance Desk

1. POLICY MANDATE & SCOPE
\u2022 Policy Focus: $input
\u2022 Applicability: Binding on all full-time staff, branch supervisors, cashiers, and contractors across $region.

2. CORE OPERATIONAL & FINANCIAL RULES ($ccy)
\u2022 Every customer sale, refund, and expense must be logged in real time with an official receipt in $ccy.
\u2022 Any single expenditure or discount above supervisory limits requires documented Owner/Manager sign-off.
\u2022 System PINs and credentials are strictly personal and must never be shared across staff members.

3. COMPLIANCE & ESCALATION
\u2022 Supervisors conduct weekly spot audits; any variance or breach must be escalated within 24 hours.
''';
      case 'risk-management':
        return '''
ENTERPRISE RISK REGISTER & INTERNAL AUDIT MATRIX ($region)
Prepared by TMG Risk & Internal Controls Practice

1. ASSESSMENT CONTEXT
\u2022 Business Scope: $input
\u2022 Reporting Currency: $ccy

2. PRIORITIZED RISK & CONTROL MATRIX
\u2022 Risk 1 \u2014 Cash & Inventory Shrinkage [Severity: HIGH]: Enforced via role-separated POS PINs, daily shift reconciliation in $ccy, and weekly stock counts.
\u2022 Risk 2 \u2014 Supplier Delivery Delays [Severity: MEDIUM]: Mitigated via pre-approved backup vendors and automated low-stock reorder alerts.
\u2022 Risk 3 \u2014 Regulatory & Tax Non-Compliance [Severity: MEDIUM]: Controlled via monthly statutory filing checklists aligned with $region regulations.
\u2022 Risk 4 \u2014 Key-Staff Dependency [Severity: MEDIUM]: Eliminated through documented SOP checklists and cross-trained branch backups.
''';
      case 'business-assistant':
        return '''
EXECUTIVE STRATEGY & ADVISORY BRIEF ($region \u2022 $ccy)
TMG Managing Partner Advisory Desk

1. EXECUTIVE SITUATION ANALYSIS
\u2022 Client Question / Priority: $input

2. TOP 3 IMMEDIATE ACTIONS (NEXT 14 DAYS)
\u2022 Action 1 (Margin Protection): Audit your top 20% revenue products/services in $ccy and eliminate unapproved discounting.
\u2022 Action 2 (Cashflow Velocity): Tighten credit collection cycles and enforce automated payment reminders for overdue accounts.
\u2022 Action 3 (Execution Rhythm): Assign clear weekly KPI owners per branch/team and review variances every Friday.

3. EXPECTED COMMERCIAL IMPACT
\u2022 Faster cash conversion, tighter cost control, and repeatable execution across $region.
''';
      case 'policy-risk-suite':
        return '''

CORPORATE GOVERNANCE POLICY & RISK REGISTER ($region)

TMG Governance, Risk & Compliance Desk

PART A: BINDING COMPANY POLICY

Policy Focus: $input
\u2022 Standard of Conduct: All staff and managers must log transactions accurately, protect company credentials, and adhere to documented approval limits in $ccy.
\u2022 Enforcement: Non-compliance must be reported within 24 hours and is subject to formal disciplinary review.

PART B: ENTERPRISE RISK MATRIX

1. Operational / Execution Disruption [Severity: HIGH] -> Control: Backup staffing, documented SOPs, and weekly audits.
2. Financial / Cash Leakage [Severity: HIGH] -> Control: Dual-signoff approvals, digital receipts ($ccy), and daily shift reconciliation.
3. Regulatory / Compliance Gap [Severity: MEDIUM] -> Control: Quarterly statutory checklist aligned with $region requirements.
''';
      case 'cv-builder':
        return '''

EXECUTIVE CURRICULUM VITAE (ATS-OPTIMIZED)

Formatted by TMG International Career Advisory

EXECUTIVE PROFILE

Accomplished professional with demonstrated expertise in "$input". Proven record of driving operational efficiency, revenue growth, and cross-functional team execution across $region.

CORE COMPETENCIES

\u2022 Strategic Operations, Budgeting & P&L Management ($ccy)
\u2022 Stakeholder Reporting, Process Engineering & Vendor Governance
\u2022 Analytics & Enterprise Tools: Microsoft Excel, Power BI, Cloud ERP/POS

QUANTIFIED CAREER IMPACT

\u2022 Delivered 25%+ improvement in workflow turnaround speed through standardized SOPs and KPI tracking.
\u2022 Managed budgets, commercial negotiations, and multi-team deliverables with 99% on-time execution.
''';
      case 'cover-letter':
        return '''

EXECUTIVE COVER LETTER

Prepared by TMG Career Advisory
Dear Hiring Committee,
I am pleased to submit my application regarding: "$input". With a strong track record of combining strategic planning with disciplined execution, I bring immediate operational and commercial value to your team.
Across my recent roles, I have consistently improved process reliability, strengthened financial controls, and delivered measurable outcomes for clients and leadership. I welcome the opportunity to discuss how my experience supports your upcoming goals.
Sincerely,
[Your Full Name]
[Your Phone / Email]
''';
      default:
        return '''

EXECUTIVE DOCUMENT AUDIT & COMPLIANCE REPORT

TMG Quality & Risk Review Desk

1. REVIEWED BRIEF

"$input"

2. DIAGNOSTIC SCORECARD & RECOMMENDATIONS

\u2022 Executive Clarity Score: 82 / 100
\u2022 Key Strengths: Clear core intent and commercial relevance.
\u2022 Recommended Upgrades:
1. Specify exact deliverable acceptance criteria and calendar deadlines.
2. State exact currency ($ccy), payment milestones, and late-payment terms explicitly.
3. Add a formal sign-off block with named authorized signatories.
''';
    }
  }
}
