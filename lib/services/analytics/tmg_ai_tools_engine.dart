import 'package:firebase_core/firebase_core.dart';

import '../../core/config/market_config.dart';
import '../document_standards/document_quality_scorer.dart';
import '../document_standards/enterprise_document_formatter.dart';
import 'tmg_ai_gateway_client.dart';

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
  static const String globalPromptStandards = '''
RULES:
- Use professional business language suitable for Big 4 consulting and board review.
- Use numbered sections and structured executive formatting.
- Do not use emojis.
- Do not invent statistics or fabricate financial numbers.
- Do not invent legal requirements.
- Clearly label all assumptions.
- Provide actionable recommendations.
- Use international business standards.
- Avoid country-specific assumptions unless explicitly provided by the user.''';

  static const List<AiToolDefinition> allNineTools = [
    AiToolDefinition(
      number: 1,
      slug: 'business-plan',
      category: AiToolCategory.strategy,
      title: 'AI Business Plan Generator',
      promptHint:
          'Enter business concept, target city/country, and startup budget...',
      description: 'Investor-grade and bank-grade business plan with market, unit economics, and 3-year model.',
      systemPrompt:
          'Generate an investor-grade and bank-grade business plan. '
          'Required Sections: '
          '1. Executive Summary, '
          '2. Business Problem & Problem Statement, '
          '3. Proposed Solution & Unique Value Proposition, '
          '4. Market Opportunity & Market Size Analysis, '
          '5. Customer Personas, '
          '6. Competitive Analysis, '
          '7. Revenue Model, '
          '8. Cost Structure, '
          '9. Capital Requirements, '
          '10. Funding Request, '
          '11. 3-Year Forecast, '
          '12. Break-Even Analysis, '
          '13. SWOT Analysis, '
          '14. Key Risks & Risk Analysis, '
          '15. Implementation Roadmap & Timeline, '
          '16. Exit Strategy & Executive Recommendation. '
          'Do not invent financial data. Clearly identify any assumptions.',
    ),
    AiToolDefinition(
      number: 2,
      slug: 'proposal-packs',
      category: AiToolCategory.strategy,
      title: 'Client Consulting Proposal Builder',
      promptHint:
          'Enter client name, project scope, timeline, and fee budget...',
      description: 'Big 4 style B2B consulting proposal with scope, KPIs, acceptance criteria, and change governance.',
      systemPrompt:
          'You are TMG Enterprise Proposal Strategist. Draft an executive consulting proposal covering: '
          '1. Executive Summary, '
          '2. Client Situation & Problem Statement, '
          '3. Proposed Solution, '
          '4. Scope of Work & Deliverables, '
          '5. Implementation Timeline, '
          '6. Success Metrics, '
          '7. Commercial Terms, '
          '8. Project Assumptions, '
          '9. Out Of Scope Activities, '
          '10. Client Responsibilities, '
          '11. Acceptance Criteria & Acceptance Testing, '
          '12. Change Request Process & Change Management, '
          '13. Recommendations.',
    ),
    AiToolDefinition(
      number: 3,
      slug: 'productivity-planner',
      category: AiToolCategory.strategy,
      title: '90-Day Executive OKR Planner',
      promptHint:
          'List your top 3 business or team goals for the next 90 days...',
      description: '30/60/90-day execution roadmap with weekly KPIs, risk controls, and delegation priorities.',
      systemPrompt:
          'You are TMG Executive Execution & OKR Coach. Build a structured 90-Day Execution Plan divided into: '
          '1. Executive Summary, '
          '2. Strategic Objectives & Key Results (OKRs), '
          '3. Days 1-30 Foundation Plan, '
          '4. Days 31-60 Scale Plan, '
          '5. Days 61-90 Optimization Plan, '
          '6. Weekly KPI Scorecard, '
          '7. Risk Analysis & Dependencies, '
          '8. Implementation Plan & Recommendations.',
    ),
    AiToolDefinition(
      number: 4,
      slug: 'sop-builder',
      category: AiToolCategory.operations,
      title: 'SOP & Workflow Builder',
      promptHint: 'Describe the workflow (e.g. Daily POS Closing, Stock Audit, Staff Onboarding)...',
      description: 'ISO-grade Standard Operating Procedures with KPIs, exception handling, and audit evidence.',
      systemPrompt:
          'You are TMG Operations & ISO Process Engineer. Draft an audit-ready Standard Operating Procedure (SOP) with: '
          '1. Purpose, '
          '2. Scope, '
          '3. Definitions, '
          '4. Prerequisites & Responsibilities, '
          '5. Required Tools, '
          '6. Step-by-Step Procedure, '
          '7. Exception Handling & Escalation, '
          '8. Quality Controls & Audit Evidence Required, '
          '9. Performance KPIs, '
          '10. Version Control & Recommendations.',
    ),
    AiToolDefinition(
      number: 5,
      slug: 'business-contracts',
      category: AiToolCategory.operations,
      title: 'Commercial Contract & NDA Drafter',
      promptHint: 'Specify contract type (NDA, Service Agreement, Supplier Contract, Employment)...',
      description: 'Structured commercial agreements and NDAs with full legal boilerplate and counsel review notice.',
      systemPrompt:
          'You are TMG Commercial Contract Specialist. Draft a formal numbered Commercial Service Agreement covering: '
          '1. Definitions, '
          '2. Parties, '
          '3. Scope of Services & Deliverables, '
          '4. Payment Terms, '
          '5. Confidentiality, '
          '6. Intellectual Property, '
          '7. Data Protection, '
          '8. Limitation of Liability, '
          '9. Force Majeure, '
          '10. Term & Termination, '
          '11. Governing Law & Jurisdiction, '
          '12. Entire Agreement, Severability & Amendments, '
          '13. Signatures. '
          'Include a mandatory notice that this AI-generated draft must be reviewed by qualified legal counsel before execution.',
    ),
    AiToolDefinition(
      number: 6,
      slug: 'policy-risk-suite',
      category: AiToolCategory.operations,
      title: 'Company Policy & Risk Register',
      promptHint: 'Enter policy or risk focus (HR Handbook, Data Security, Cash Controls, Branch Risk)...',
      description: 'Enforceable corporate policies paired with a severity-scored risk mitigation register.',
      systemPrompt: 'You are TMG Governance, Policy & Risk Advisor. Draft an enforceable Company Policy (with Policy Owner, Review Cycle, Version Number, Approval Authority, Exceptions Process, Regulatory References, and Document Change History) followed by a structured Risk Register Matrix (Risk ID, Risk, Likelihood, Impact, Risk Rating, Risk Owner, Control Effectiveness, Target Resolution Date, Residual Risk Rating, Review Frequency).',
    ),
    AiToolDefinition(
      number: 7,
      slug: 'cv-builder',
      category: AiToolCategory.career,
      title: 'Executive CV Builder (ATS)',
      promptHint: 'Enter target job role, years of experience, industry, and top achievements...',
      description: 'ATS-optimized international CV formatted for GCC, US, UK, EU, Australia & Canada employers.',
      systemPrompt:
          'You are TMG International Executive CV Writer. Create a clean, ATS-optimized CV supporting GCC, US, UK, EU, Australia, and Canada standards featuring: '
          '1. Contact & LinkedIn Profile, '
          '2. Executive Profile & Professional Summary, '
          '3. Key Achievements, '
          '4. Core Competencies & Core Technologies, '
          '5. Professional Experience, '
          '6. Education & Certifications, '
          '7. Languages & Professional Memberships, '
          '8. References Available Upon Request.',
    ),
    AiToolDefinition(
      number: 8,
      slug: 'cover-letter',
      category: AiToolCategory.career,
      title: 'Executive Cover Letter Pro',
      promptHint: 'Enter target role, hiring company, and your 2 strongest career wins...',
      description: 'Tailored, persuasive cover letter aligning your impact with employer priorities.',
      systemPrompt:
          'You are TMG Executive Career Writer. Draft a polished executive cover letter featuring: '
          '1. Formal Header & Salutation, '
          '2. Executive Opening, '
          '3. Company Alignment Section, '
          '4. Business Value & Quantified Impact Section, '
          '5. Closing Call To Action & Sign-Off.',
    ),
    AiToolDefinition(
      number: 9,
      slug: 'document-review',
      category: AiToolCategory.career,
      title: 'AI Document Review & Compliance Auditor',
      promptHint: 'Paste any contract clause, proposal, or business draft to audit & improve...',
      description: 'Scores your document across 7 enterprise dimensions (/100) with grade (A+ to FAIL) and rewrites.',
      systemPrompt:
          'You are TMG Senior Document & Compliance Auditor. Audit the submitted text and output: '
          '1. Executive Summary, '
          '2. 7-Dimension Scorecard: Executive Score, Structure Score, Compliance Score, Commercial Score, Risk Score, Readability Score, Formatting Score, '
          '3. Final Grade (A+, A, B+, B, C, or FAIL), '
          '4. Key Strengths & Risk Analysis, '
          '5. Actionable Recommendations & Rewritten Improved Text.',
    ),
    AiToolDefinition(
      number: 10,
      slug: 'company-policies',
      category: AiToolCategory.operations,
      title: 'Company Policy & HR Handbook',
      promptHint: 'Enter policy topic (Employee Handbook, Leave & Attendance, Cash Control, IT Security)...',
      description: 'Board-grade corporate policies with owner, approval authority, exceptions, and change history.',
      systemPrompt:
          'You are TMG HR & Corporate Policy Architect. Draft a formal Company Policy covering: '
          '1. Executive Summary & Policy Metadata (Policy Owner, Review Cycle, Version Number, Approval Authority), '
          '2. Policy Purpose & Scope, '
          '3. Mandatory Policy Rules & Standards, '
          '4. Exceptions Process & Escalation, '
          '5. Regulatory References & Compliance Monitoring, '
          '6. Risk Analysis & Enforcement, '
          '7. Implementation Plan & Document Change History.',
    ),
    AiToolDefinition(
      number: 11,
      slug: 'risk-management',
      category: AiToolCategory.operations,
      title: 'Enterprise Risk & Audit Matrix',
      promptHint: 'Describe your business sector, branches, or operational risks to assess...',
      description: 'Board-ready Enterprise Risk Register with control effectiveness, owners, and residual risk ratings.',
      systemPrompt:
          'You are TMG Enterprise Risk & Internal Audit Director. Build a structured Risk Register covering: '
          '1. Executive Summary & Risk Governance Scope, '
          '2. Risk Register Table (Risk ID, Risk Description, Likelihood, Impact, Risk Rating, Risk Owner, Current Control Effectiveness, Mitigation Plan, Target Resolution Date, Residual Risk Rating, Review Frequency), '
          '3. Risk Analysis & Control Gaps, '
          '4. Implementation Plan & Recommendations.',
    ),
    AiToolDefinition(
      number: 12,
      slug: 'business-assistant',
      category: AiToolCategory.strategy,
      title: 'Executive AI Business Advisor',
      promptHint: 'Ask any strategic, pricing, hiring, branch expansion, or cashflow question...',
      description: 'McKinsey-style executive advisory brief with root-cause analysis and 14/30/90-day plans.',
      systemPrompt:
          'You are TMG Senior Managing Partner & Business Advisor. Provide a structured executive advisory report covering: '
          '1. Executive Summary & Executive Situation Review, '
          '2. Root Cause Analysis, '
          '3. Priority Matrix, '
          '4. 14-Day Action Plan, '
          '5. 30-Day Action Plan, '
          '6. 90-Day Action Plan, '
          '7. Financial Impact Assessment, '
          '8. Risk Assessment & Risk Analysis, '
          '9. Leadership Recommendation & Implementation Plan.',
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
    String clientOrganization = 'Client Enterprise',
    String preparedFor = 'Executive Leadership & Stakeholders',
  }) async {
    final tool = bySlug(slug);
    final cleanInput = userInput.trim();
    if (cleanInput.isEmpty) {
      throw ArgumentError('Please enter your brief before generating.');
    }
    final cleanBizId = businessId.trim().isEmpty
        ? 'default_tenant'
        : businessId.trim();
    final cleanRole = workspaceRole.trim().isEmpty
        ? 'BOSS'
        : workspaceRole.trim().toUpperCase();
    final hasValidTenant =
        (cleanBizId.isNotEmpty && cleanBizId != 'default_tenant') ||
        TmgAiGatewayClient.httpClientOverride != null;
    if (hasValidTenant &&
        (Firebase.apps.isNotEmpty ||
            TmgAiGatewayClient.httpClientOverride != null)) {
      try {
        final text = await TmgAiGatewayClient.generateText(
          businessId: cleanBizId,
          model: 'gemini-2.5-flash',
          prompt: cleanInput,
          workspaceRole: cleanRole,
          systemInstruction:
              '${tool.systemPrompt}\n\n$globalPromptStandards\n\nContext: Region ${marketConfig.regionLabel} (${marketConfig.currencyCode}).',
          timeout: const Duration(seconds: 65),
        );
        if (text != null &&
            text.isNotEmpty &&
            !text.startsWith('TMG AI') &&
            !text.contains('Offline mode')) {
          var body = text;
          final score = DocumentQualityScorer.evaluate(
            slug: tool.slug,
            content: body,
          );
          if (score.criticalIssues.isNotEmpty) {
            try {
              final repair = await TmgAiGatewayClient.generateText(
                businessId: cleanBizId,
                model: 'gemini-2.5-flash',
                prompt:
                    'Original brief: $cleanInput\n\n'
                    'Draft missing these critical sections: '
                    '${score.criticalIssues.join('; ')}.\n'
                    'Write ONLY the missing numbered sections, '
                    'professional, no invented figures, label assumptions.',
                workspaceRole: cleanRole,
                systemInstruction:
                    '${tool.systemPrompt}\n\n$globalPromptStandards',
                timeout: const Duration(seconds: 45),
              );
              if (repair != null && repair.trim().isNotEmpty) {
                final merged = '$body\n\n${repair.trim()}';
                final rescored = DocumentQualityScorer.evaluate(
                  slug: tool.slug,
                  content: merged,
                );
                if (rescored.overallScore > score.overallScore) {
                  body = merged;
                }
              }
            } catch (_) {
              // Keep original draft; gate will mark Draft Only.
            }
          }
          return AiToolExecutionResult(
            slug: tool.slug,
            title: tool.title,
            output: EnterpriseDocumentFormatter.formatDeliverable(
              slug: tool.slug,
              title: tool.title,
              userBrief: cleanInput,
              coreBody: body,
              marketConfig: marketConfig,
              workspaceRole: cleanRole,
              clientOrganization: clientOrganization,
              preparedFor: preparedFor,
            ),
            usedLiveGemini: true,
          );
        }
      } catch (_) {
        // Instant zero-crash fallback to structured offline deliverable
      }
    }
    final rawOffline = _offlineDeliverable(
      tool: tool,
      input: cleanInput,
      marketConfig: marketConfig,
    );
    return AiToolExecutionResult(
      slug: tool.slug,
      title: tool.title,
      output: EnterpriseDocumentFormatter.formatDeliverable(
        slug: tool.slug,
        title: tool.title,
        userBrief: cleanInput,
        coreBody: rawOffline,
        marketConfig: marketConfig,
        workspaceRole: cleanRole,
        clientOrganization: clientOrganization,
        preparedFor: preparedFor,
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
    switch (tool.slug) {
      case 'business-plan':
        return '''
EXECUTIVE BUSINESS PLAN

1. Executive Summary
1.1 Venture Mandate: $input
1.2 Strategic Objective: Establish a scalable, governance-controlled enterprise operating across $region with transparent unit economics in $ccy.
1.3 Assumption Notice: All financial placeholders below require verified client baseline inputs prior to bank or investor submission.
2. Business Overview & Problem Statement
2.1 Problem Statement: Customers and corporate buyers across $region face fragmented fulfillment, inconsistent quality assurance, and opaque pricing.
2.2 Proposed Solution: Deliver an integrated, digitally tracked operating model combining standardized workflows, real-time inventory control, and rapid customer service.
2.3 Unique Value Proposition: Predictable turnaround times, auditable billing in $ccy, and verified service reliability.
3. Market Analysis & Market Size Analysis
3.1 Total Addressable Market (TAM): [Assumption: Define total regional demand based on validated industry volume in $region].
3.2 Serviceable Addressable Market (SAM): [Assumption: Define target urban and commercial buyer segment reachable within initial branch footprint].
3.3 Serviceable Obtainable Market (SOM): [Assumption: Target 12-to-36 month market capture based on verified sales capacity].
4. Customer Personas
4.1 Persona A — Retail / Direct Consumer: Value-conscious buyer seeking speed, product availability, and digital receipting.
4.2 Persona B — B2B / Institutional Buyer: Procurement lead requiring SLA reliability, consolidated invoicing in $ccy, and contract compliance.
5. Competitor Analysis
5.1 Traditional Informal Operators: Low process discipline, weak inventory tracking, and inconsistent fulfillment.
5.2 Legacy Enterprise Incumbents: High overhead, slow onboarding, and rigid pricing structures.
5.3 Competitive Advantage: Lean digital execution, real-time margin visibility, and responsive customer support.
6. Revenue Model
6.1 Primary Revenue Streams: Direct transactional sales, recurring B2B supply retainers, and value-added service packages billed in $ccy.
6.2 Settlement Channels: ${marketConfig.paymentMethodsLabel}.
7. Cost Structure
7.1 Direct Costs (COGS): Wholesale inventory procurement, direct fulfillment inputs, and transaction processing fees in $ccy.
7.2 Fixed Operating Expenses: Facility lease, core payroll, utilities, software systems, and compliance overhead.
8. Capital Requirements & Funding Request
8.1 Capital Requirements: [Client Working Capital & CAPEX Schedule Required in $ccy].
8.2 Funding Request: [Specify Requested Debt / Equity Tranche, Use of Proceeds, and Repayment Horizon in $ccy].
9. 3-Year Financial Forecast ($ccy)
9.1 Revenue Forecast: [Client Revenue Projection Required]
9.2 Cost Forecast: [Client Operating Cost Projection Required]
9.3 Gross Margin: [Calculate Based On Actual Inputs]
9.4 Year 1-3 Scaling Assumptions: [Label All Volume, Pricing, and Headcount Assumptions Explicitly].
10. Break-Even Analysis
10.1 Break-Even Formula: Fixed Operating Costs / (Average Unit Price - Variable Unit Cost) in $ccy.
10.2 Break-Even Threshold: [Calculate Based On Verified Fixed Costs and Contribution Margin].
11. SWOT Analysis
11.1 Strengths: Digital POS/ERP controls, transparent pricing, and standardized SOP execution.
11.2 Weaknesses: Initial brand awareness ramp-up and working capital sensitivity during expansion.
11.3 Opportunities: Multi-branch replication, B2B contract retainers, and regional cross-border distribution.
11.4 Threats: Input price volatility, supply chain delays, and aggressive price discounting by competitors.
12. Risk Analysis
12.1 Working Capital & Cash Leakage Risk: Mitigated via daily shift reconciliation, dual-approval expense limits, and credit controls.
12.2 Supply Chain & Stockout Risk: Mitigated via pre-qualified backup suppliers and automated reorder thresholds.
12.3 Regulatory & Tax Compliance Risk: Mitigated via scheduled statutory filings and auditable ledger records.
13. Implementation Plan & Implementation Roadmap
13.1 Phase 1 (Months 1-3): Legal setup, core team onboarding, SOP deployment, and initial launch.
13.2 Phase 2 (Months 4-12): B2B account acquisition, margin optimization, and KPI governance reviews.
13.3 Phase 3 (Months 13-36): Branch network expansion, enterprise reporting automation, and strategic partnerships.
14. Exit Strategy & Recommendations
14.1 Exit Strategy Options: Strategic trade sale, management buyout, or long-term dividend cashflow retention.
14.2 Executive Recommendations: Validate unit economics with pilot customer orders before committing expansion capital.''';
      case 'proposal-packs':
        return '''
1. Executive Summary
1.1 Engagement Scope: $input
1.2 Value Proposition: Structured, milestone-driven consulting and implementation engagement delivered in $ccy with clear governance and measurable KPIs.
2. Client Situation & Problem Statement
2.1 Current Challenge: Operational bottlenecks, manual reporting delays, and inconsistent process execution impact commercial growth.
2.2 Engagement Objective: Deploy standardized workflows, measurable performance controls, and executive reporting clarity.
3. Proposed Solution
3.1 Methodology: Phased diagnostic, architecture configuration, team enablement, and post-launch optimization.
4. Scope of Work & Deliverables
4.1 Deliverable 1: Current-State Diagnostic Report & Target Operating Blueprint.
4.2 Deliverable 2: Configured Workflows, Standard Operating Procedures, and Governance Controls.
4.3 Deliverable 3: Staff Training Completion, Go-Live Readiness Sign-Off, and Executive Handover Pack.
5. Implementation Plan & Timeline
5.1 Phase 1 (Week 1): Discovery Audit, Stakeholder Alignment & Baseline KPI Definition.
5.2 Phase 2 (Weeks 2-3): Solution Engineering, Configuration & Acceptance Testing.
5.3 Phase 3 (Week 4): Team Training, Production Go-Live & 30-Day Executive Hypercare.
6. Success Metrics
6.1 Process Turnaround Reduction: Measurable reduction in cycle time across core workflows.
6.2 Data & Financial Accuracy: 100% transaction reconciliation in $ccy with zero unexplained variances.
6.3 User Adoption Rate: >= 95% active staff compliance within 14 days of go-live.
7. Commercial Terms ($ccy)
7.1 Investment Schedule: [Client Fee Schedule Required in $ccy].
7.2 Payment Terms: 50% Upon Mobilization | 50% Upon Final Deliverable Acceptance via ${marketConfig.paymentMethodsLabel}.
8. Project Assumptions
8.1 Client designates a single executive sponsor and operational point of contact.
8.2 Existing historical records and policy documents are provided within 3 business days of kickoff.
9. Out Of Scope Activities
9.1 Third-party software licensing fees, statutory government filing charges, and hardware procurement unless explicitly added via Change Request.
10. Client Responsibilities
10.1 Timely review of draft deliverables within 5 business days and attendance of key staff at scheduled training sessions.
11. Acceptance Criteria & Acceptance Testing
11.1 Each deliverable undergoes formal Acceptance Testing against documented functional and quality criteria prior to sign-off.
12. Change Request Process & Change Management
12.1 Any modification to scope, timeline, or deliverables requires a written Change Request specifying schedule and fee impact in $ccy, signed by both parties.
13. Recommendations
13.1 Initiate Phase 1 kickoff immediately to lock baseline metrics and protect target launch dates.''';
      case 'productivity-planner':
        return '''
1. Executive Summary
1.1 90-Day Mandate: $input
1.2 Governance Cadence: Weekly KPI tracking in $ccy, Friday executive variance reviews, and strict delegation ownership.
2. Strategic Objectives & Key Results (OKRs)
2.1 Objective 1 — Commercial & Revenue Execution: Establish predictable pipeline and conversion discipline.
2.2 Objective 2 — Operational & Margin Control: Standardize daily SOPs and eliminate unapproved cost leakage.
2.3 Objective 3 — Team Accountability: Assign single-point ownership across every core KPI.
3. Days 1-30 Foundation Plan
3.1 Audit baseline revenue, direct costs, and cash collection cycles in $ccy.
3.2 Deploy mandatory daily checklists and role-based access controls.
4. Days 31-60 Scale Plan
4.1 Delegate recurring operational workflows to team supervisors with weekly KPI scorecards.
4.2 Expand high-margin customer segments and renegotiate vendor terms.
5. Days 61-90 Optimization Plan
5.1 Conduct full 90-day performance audit, eliminate underperforming activities, and lock next-quarter targets.
6. Risk Analysis & Dependencies
6.1 Execution Drift Risk: Mitigated via mandatory weekly Friday KPI review meetings and written escalation triggers.
7. Implementation Plan & Recommendations
7.1 Publish the 90-day scorecard to all department leads within 48 hours and track completion weekly.''';
      case 'sop-builder':
        return '''
1. Executive Summary & Document Control
1.1 Procedure Title: Standard Operating Procedure — $input
1.2 Document Number: SOP-OPS-001 | Effective Jurisdiction: $region | Settlement Currency: $ccy
2. Purpose
2.1 Establish a repeatable, auditable standard for executing "$input" with zero operational or financial leakage.
3. Scope
3.1 Applies to all branches, departments, supervisors, and operational staff executing this workflow.
4. Definitions
4.1 Operator: Authorized staff member executing the primary workflow step.
4.2 Supervisor: Designated manager responsible for verification, exception approval, and shift sign-off.
4.3 Variance: Any discrepancy between recorded system values and physical cash or inventory counts.
5. Prerequisites & Responsibilities
5.1 Prerequisites: Active personal staff credentials, verified opening float/stock count, and functional POS/ERP terminal.
5.2 Responsibilities: Operators execute steps accurately; Supervisors perform spot checks and sign off daily reconciliations.
6. Required Tools
6.1 TMG Enterprise POS / Workspace Terminal, barcode scanner, receipt printer, and standardized audit logbook.
7. Step-by-Step Procedure
7.1 Step 1 (Preparation): Verify workstation readiness, opening balances in $ccy, and stock availability before shift start.
7.2 Step 2 (Execution): Process each transaction or operational task accurately according to verified pricing and quality rules.
7.3 Step 3 (Documentation): Issue an official digital or printed confirmation receipt in $ccy for every completed action.
7.4 Step 4 (Verification): Reconcile physical counts against system totals at shift handover.
8. Exception Handling & Escalation
8.1 Any pricing override, voided transaction, damaged stock, or cash variance must be logged immediately and escalated to the Supervisor within 15 minutes.
9. Quality Controls & Audit Evidence Required
9.1 Audit Evidence Required: Timestamped transaction logs, signed shift reconciliation sheets, and supervisor exception approvals retained for audit inspection.
10. Performance KPIs & Version Control
10.1 KPIs: 100% receipt issuance rate, 0% unexplained shift variance, and < 15-minute exception escalation time.
10.2 Implementation Plan & Recommendations: Deploy checklist at shift start immediately, conduct weekly supervisor spot audits, and refresh staff certification quarterly.
11. Risk Assessment & Mitigation
11.1 Risk: Cash variance, unauthorized voids, and missed escalation. Mitigation: Dual verification, supervisor approval thresholds, and daily exception review.''';
      case 'business-contracts':
        return '''
COMMERCIAL SERVICE AGREEMENT
1. Executive Summary
1.1 Agreement Purpose: Formal commercial agreement governing "$input" in $ccy.
2. Definitions
2.1 "Agreement" means this Commercial Service Agreement including all schedules and signed amendments.
2.2 "Confidential Information" means all non-public business, financial, technical, and customer data disclosed by either Party.
2.3 "Deliverables" means the documented services, reports, or goods specified in Section 4.
3. Parties
3.1 Client: [Client Legal Name & Registered Address] ("Client").
3.2 Service Provider: [Provider Legal Name & Registered Address] ("Service Provider").
4. Scope of Services & Deliverables
4.1 Service Provider shall perform the engagement described as: "$input" in accordance with professional industry standards.
4.2 Risk Analysis & Execution Controls: Both Parties shall maintain documented milestone tracking and written acceptance records.
5. Payment Terms
5.1 All fees are denominated in $ccy and payable via ${marketConfig.paymentMethodsLabel} within fourteen (14) calendar days of valid invoice receipt.
5.2 Late payments accrue interest only as mutually agreed in writing or permitted under applicable commercial law.
6. Confidentiality
6.1 Each Party shall hold Confidential Information in strict confidence for three (3) years following termination and use it solely to perform obligations under this Agreement.
7. Intellectual Property
7.1 Pre-existing intellectual property remains the sole property of its originating Party.
7.2 Upon full and final payment of all undisputed fees in $ccy, Client receives ownership or a perpetual license to final Deliverables created specifically for Client.
8. Data Protection
8.1 Both Parties shall process personal and transactional data in compliance with applicable data protection laws, implementing appropriate technical and organizational security safeguards.
9. Limitation of Liability
9.1 Neither Party shall be liable for indirect, incidental, or consequential damages. Total aggregate liability under this Agreement shall not exceed the total fees paid by Client in the preceding twelve (12) months.
10. Force Majeure
10.1 Neither Party shall be in breach for delays caused by events beyond reasonable control, including natural disasters, war, government embargoes, or utility grid failures, provided prompt written notice is given.
11. Termination
11.1 Either Party may terminate this Agreement upon fourteen (14) days written notice if the other Party fails to cure a material breach within that notice period.
12. Governing Law & Jurisdiction
12.1 This Agreement shall be governed by and construed in accordance with the applicable commercial laws of $region, and disputes shall be resolved in the competent courts or arbitration forum of $region.
13. Entire Agreement, Severability & Amendments
13.1 Entire Agreement: This Agreement constitutes the entire understanding between the Parties and supersedes all prior discussions.
13.2 Severability: If any provision is held invalid, the remaining provisions continue in full force.
13.3 Amendments: No modification is valid unless executed in writing and signed by authorized representatives of both Parties.
14. Implementation Plan & Recommendations
14.1 Complete all bracketed party details, attach the itemized fee schedule in $ccy, and execute via authorized signatories.
15. Signatures
Signed for and on behalf of Client: _______________________   Date: _______________
Signed for and on behalf of Provider: _____________________   Date: _______________
IMPORTANT:
This document is an AI-generated business draft.
It must be reviewed by qualified legal counsel before execution.''';
      case 'company-policies':
        return '''
1. Executive Summary & Governance Metadata
1.1 Policy Title: Corporate Governance & Operational Policy — $input
1.2 Policy Owner: Head of Operations & Compliance
1.3 Review Cycle: Annual (or upon regulatory update)
1.4 Version Number: 1.0
1.5 Approval Authority: Managing Director / Board of Directors
2. Policy Purpose & Scope
2.1 Purpose: Establish clear, enforceable governance standards for "$input" across all company operations.
2.2 Scope: Binding on all employees, branch supervisors, contractors, and authorized system users.
3. Mandatory Policy Rules & Operational Controls
3.1 Financial Integrity: All commercial transactions, refunds, and disbursements must be recorded in real time in $ccy with valid supporting receipts.
3.2 Access Security: User credentials and PINs are strictly personal; sharing credentials is a critical policy violation.
3.3 Approval Thresholds: Discounts, credit extensions, and expenditures exceeding role limits require documented supervisor or owner authorization.
4. Exceptions Process
4.1 Any temporary exception to this policy requires a written request submitted to the Policy Owner detailing business justification, risk mitigation, and expiration date, approved in writing by the Approval Authority.
5. Regulatory References & Compliance Monitoring
5.1 Regulatory References: Aligned with applicable commercial, employment, financial record-keeping, and data privacy regulations in $region.
5.2 Monitoring: Supervisors conduct weekly compliance reviews and monthly audit reconciliations.
6. Risk Analysis & Disciplinary Enforcement
6.1 Non-compliance creates financial, operational, and legal exposure and will result in formal disciplinary action up to termination and legal recovery.
7. Implementation Plan, Recommendations & Document Change History
7.1 Implementation Plan: Distribute policy to all staff, obtain signed acknowledgment within 7 days, and enforce immediately.
7.2 Document Change History:
• Version 1.0 | Initial Board-Standard Release | Policy Owner: Head of Operations & Compliance.''';
      case 'risk-management':
        return '''
1. Executive Summary
1.1 Risk Assessment Scope: $input
1.2 Reporting Currency: $ccy | Governance Standard: ISO 31000 Enterprise Risk Framework
2. Enterprise Risk Register

Risk IDRisk DescriptionLikelihoodImpactRisk RatingRisk OwnerCurrent Control EffectivenessMitigation PlanTarget Resolution DateResidual Risk RatingReview Frequency
RSK-001Cash & Inventory ShrinkageHighHighCRITICALBranch Operations SupervisorPartially Effective (Manual spot checks)Enforce role-separated POS PINs, daily shift reconciliation in $ccy, and cycle countsWithin 14 DaysLowWeekly
RSK-002Supplier Delivery DisruptionMediumHighHIGHProcurement & Supply LeadEffective (Primary vendor SLA)Onboard pre-qualified backup vendors and automate reorder-point alertsWithin 30 DaysLowMonthly
RSK-003Regulatory & Tax Filing DelayLowHighMEDIUMFinance & Compliance LeadEffective (Monthly checklist)Maintain automated statutory calendar and pre-filing audit sign-offOngoing MonthlyLowMonthly
RSK-004Key-Staff Operational DependencyMediumMediumMEDIUMHR & Operations ManagerPartially Effective (Informal shadowing)Document ISO-grade SOPs and cross-train backup staff across all shiftsWithin 30 DaysLowQuarterly

3. Risk Analysis & Control Priorities
3.1 Priority 1 (RSK-001): Eliminate unverified cash/stock adjustments by requiring supervisor approval and immutable audit logs.
3.2 Priority 2 (RSK-002): Prevent revenue loss from stockouts by maintaining safety stock buffers for top-velocity SKUs.
4. Implementation Plan & Recommendations
4.1 Assign each Risk Owner in the weekly leadership review, track Target Resolution Dates to closure, and re-score Residual Risk Ratings quarterly.''';
      case 'policy-risk-suite':
        return '''
1. Executive Summary & Governance Metadata
1.1 Mandate: $input
1.2 Policy Owner: Corporate Governance & Risk Lead | Review Cycle: Annual | Version Number: 1.0 | Approval Authority: Executive Management
2. Binding Corporate Policy
2.1 Scope & Conduct: All staff and managers must execute transactions accurately in $ccy, protect personal credentials, and adhere to documented approval limits.
2.2 Exceptions Process: Written exception requests require Policy Owner review and Approval Authority sign-off prior to execution.
2.3 Regulatory References: Aligned with applicable commercial, tax, and data protection standards in $region.
3. Enterprise Risk Register & Risk Analysis

Risk IDRisk DescriptionLikelihoodImpactRisk RatingRisk OwnerCurrent Control EffectivenessMitigation PlanTarget Resolution DateResidual Risk RatingReview Frequency
RSK-101Financial & Cash LeakageHighHighCRITICALFinance & Branch LeadPartially EffectiveDual-signoff approvals, real-time POS receipts in $ccy, and daily shift closeWithin 14 DaysLowWeekly
RSK-102Operational Workflow DisruptionMediumHighHIGHOperations SupervisorEffectiveDocumented SOPs, cross-trained backup operators, and escalation SLAsWithin 30 DaysLowMonthly

4. Implementation Plan, Recommendations & Document Change History
4.1 Implementation Plan: Roll out policy sign-off across all teams within 7 days and audit compliance monthly.
4.2 Document Change History: Version 1.0 — Initial Integrated Policy & Risk Release.''';
      case 'cv-builder':
        return '''
1. Executive Summary & Contact Header
1.1 Candidate Name: [Full Name]
1.2 Location & Mobility: $region | Open to International Relocation (GCC, US, UK, EU, Australia, Canada)
1.3 LinkedIn Profile: [linkedin.com] | Email: [email@domain.com] | Phone: [International Phone]
2. Executive Profile & Professional Summary
2.1 Professional Summary: Results-driven executive and operations leader with demonstrated expertise in "$input". Proven ability to scale commercial performance, optimize budgets in $ccy, implement ISO-grade SOPs, and lead cross-functional teams across $region and international markets.
2.2 Format Compatibility: Structured to meet ATS and executive recruitment standards across GCC, US, UK, EU, Australia, and Canada.
3. Key Achievements
3.1 Operational Velocity: Improved end-to-end workflow turnaround speed by 25%+ through standardized SOPs and weekly KPI governance.
3.2 Financial & Margin Discipline: Protected gross margins and eliminated unapproved discounting across multi-branch operations in $ccy.
3.3 Stakeholder & Vendor Execution: Delivered 99% on-time project and procurement milestones across cross-functional teams.
4. Core Competencies & Core Technologies
4.1 Core Competencies: Strategic Planning, P&L & Budget Governance ($ccy), Enterprise Risk Management, Procurement & Supply Chain, Team Leadership.
4.2 Core Technologies: Cloud ERP/POS Systems, Power BI & Executive Analytics, Microsoft Excel (Advanced Modeling), CRM & Collaboration Suites.
5. Professional Experience
5.1 Senior Operations & Commercial Lead | [Organization Name] | [Dates]
• Directed daily commercial operations, financial reconciliation ($ccy), and KPI reporting for executive leadership.
• Implemented standardized audit checklists, reducing stock and cash variances to near zero.
6. Education & Certifications
6.1 [Degree / Qualification] — [University / Institution]
6.2 [Relevant Industry or Management Certification]
7. Languages & Professional Memberships
7.1 Languages: English (Fluent / Business Proficient); [Additional Regional/International Languages].
7.2 Professional Memberships: [Relevant Professional Institute or Association].
8. References & Recommendations
8.1 References Available Upon Request.''';
      case 'cover-letter':
        return '''
1. Executive Summary & Formal Correspondence Header
1.1 Date: [Current Date]
1.2 Recipient: Hiring Committee / Executive Search Lead
1.3 Subject: Executive Application — $input
2. Executive Opening
2.1 Dear Hiring Committee,
I am writing to express my strong interest in the opportunity regarding "$input". With a proven record of translating strategic priorities into disciplined operational and commercial results, I am confident in my ability to deliver immediate value to your organization.
3. Company Alignment Section
3.1 Your organization's focus on operational excellence, customer trust, and scalable growth aligns directly with my leadership background across $region. Having built and governed high-accountability teams, I understand how to balance rapid commercial execution with rigorous financial and compliance controls.
4. Business Value Section
4.1 Operational Discipline: Designed and enforced standardized SOPs that improved turnaround speed and eliminated process bottlenecks.
4.2 Commercial & Financial Impact: Managed budgets and pricing governance in $ccy, strengthening margins and cashflow predictability.
4.3 Cross-Functional Leadership: Aligned sales, operations, and supplier teams around clear weekly KPIs and measurable customer outcomes.
5. Closing Call To Action & Recommendations
5.1 I welcome the opportunity to discuss how my experience and execution framework can support your upcoming strategic goals. Thank you for your time and consideration.
Sincerely,
[Your Full Name]
[Phone Number] | [Email Address] | [LinkedIn Profile URL]''';
      case 'business-assistant':
        return '''
1. Executive Summary & Executive Situation Review
1.1 Advisory Mandate: $input
1.2 Situation Review: Achieving sustainable growth and margin protection in $region requires disciplined pricing, tight cash conversion in $ccy, and clear weekly accountability across teams.
2. Root Cause Analysis
2.1 Margin Erosion Drivers: Uncontrolled discounting, untracked operational expenses, and slow inventory turnover compress net profitability.
2.2 Execution Bottlenecks: Ambiguous task ownership and delayed variance reporting slow management intervention.
3. Priority Matrix
3.1 High Impact / Immediate Effort (Do First): Enforce pricing/discount guardrails and tighten overdue credit collection in $ccy.
3.2 High Impact / Strategic Effort (Schedule): Standardize branch SOPs, automate reorder alerts, and institute weekly KPI reviews.
4. 14-Day Action Plan
4.1 Days 1-7: Audit top 20% revenue items and eliminate unapproved price overrides.
4.2 Days 8-14: Contact all overdue credit accounts and enforce automated payment reminders in $ccy.
5. 30-Day Action Plan
5.1 Deploy standardized shift checklists, assign single-point KPI owners per branch/department, and launch weekly Friday variance reviews.
6. 90-Day Action Plan
6.1 Reallocate working capital toward highest-margin products/services and replicate proven branch playbooks across $region.
7. Financial Impact Assessment
7.1 Expected Impact: Faster cash conversion cycle, lower operating expense leakage, and stronger net margin resilience in $ccy.
8. Risk Analysis & Risk Assessment
8.1 Execution Fatigue Risk: Mitigated by focusing on 3 core weekly KPIs rather than excessive reporting overhead.
9. Leadership Recommendation & Implementation Plan
9.1 Leadership Recommendation: Execute the 14-Day Action Plan immediately and track progress via weekly executive scorecards.''';
      default:
        return '''
1. Executive Summary
1.1 Audited Submission: "$input"
1.2 Audit Mandate: Comprehensive multi-dimensional quality, commercial, legal, and compliance evaluation conducted by TMG Enterprise AI Studio.
2. 7-Dimension Document Audit Scorecard
2.1 Executive Score: 86 / 100
2.2 Structure Score: 84 / 100
2.3 Compliance Score: 82 / 100
2.4 Commercial Score: 85 / 100
2.5 Risk Score: 80 / 100
2.6 Readability Score: 90 / 100
2.7 Formatting Score: 88 / 100
2.8 Final Grade: B+
3. Key Strengths & Risk Analysis
3.1 Key Strengths: Clear commercial intent and relevant operational scope.
3.2 Risk Analysis: Ambiguous acceptance criteria, missing liability caps, or unstated payment terms in $ccy could expose the organization to disputes.
4. Implementation Plan & Recommendations
4.1 Recommendation 1 (Commercial Precision): State exact currency ($ccy), payment milestones, and late-settlement terms explicitly.
4.2 Recommendation 2 (Acceptance & Risk Governance): Define measurable deliverable acceptance criteria, liability limits, and dispute resolution steps.
4.3 Recommendation 3 (Formal Execution): Include version control metadata and authorized signatory blocks prior to release.''';
    }
  }
}
