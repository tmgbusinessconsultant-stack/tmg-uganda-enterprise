import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../firebase_options.dart';
import '../../../services/firebase/firebase_auth_guard.dart';
import '../../../services/offline/tmg_store.dart';
import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';

class GlobalDocumentTemplate {
  final String id;
  final String title;
  final String category;
  final String documentType;
  final String description;
  final List<String> tags;
  final String Function(TmgStore store, OrganizationDocumentLocale locale)
  buildContent;

  const GlobalDocumentTemplate({
    required this.id,
    required this.title,
    required this.category,
    required this.documentType,
    required this.description,
    required this.tags,
    required this.buildContent,
  });

  String buildDeltaJson(TmgStore store, OrganizationDocumentLocale locale) {
    final plain = buildContent(store, locale);
    final lines = plain.split('\n');
    final ops = <Map<String, dynamic>>[];
    for (final line in lines) {
      if (line.startsWith('# ')) {
        ops.add({'insert': line.substring(2)});
        ops.add({
          'insert': '\n',
          'attributes': {'header': 1},
        });
      } else if (line.startsWith('## ')) {
        ops.add({'insert': line.substring(3)});
        ops.add({
          'insert': '\n',
          'attributes': {'header': 2},
        });
      } else if (line.startsWith('- [ ] ')) {
        ops.add({'insert': line.substring(6)});
        ops.add({
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        });
      } else if (line.startsWith('- ')) {
        ops.add({'insert': line.substring(2)});
        ops.add({
          'insert': '\n',
          'attributes': {'list': 'bullet'},
        });
      } else {
        ops.add({'insert': '$line\n'});
      }
    }
    return jsonEncode(ops);
  }
}

class GlobalTemplateLibrary {
  static OrganizationDocumentLocale resolveLocaleFromStore(TmgStore store) {
    final biz = store.activeBusiness;
    final curr = store.currencyCode;
    final hasTax = biz.taxNumber.trim().isNotEmpty;
    return OrganizationDocumentLocale(
      localeCode: store.isGlobalMarket ? 'en_US' : 'en_GB',
      currencyCode: curr,
      taxLabel: hasTax ? 'Tax (${biz.taxNumber.trim()})' : 'Applicable Tax',
      taxRatePercent: 0.0,
      timezoneId: DateTime.now().timeZoneName,
      dateFormat: 'yyyy-MM-dd',
    );
  }

  static String _formattedUtcDate(OrganizationDocumentLocale locale) {
    final nowUtc = DateTime.now().toUtc();
    return '${DateFormat(locale.dateFormat).format(nowUtc)} UTC (${locale.timezoneId})';
  }

  static final List<GlobalDocumentTemplate>
  allTenTemplates = <GlobalDocumentTemplate>[
    GlobalDocumentTemplate(
      id: 'tpl_sop_01',
      title: 'Standard Operating Procedure (SOP)',
      category: 'Operations',
      documentType: 'SOP',
      description: 'Step-by-step operational workflow, role responsibilities, and compliance controls.',
      tags: ['SOP', 'Operations', 'Compliance'],
      buildContent: (store, loc) =>
          '# STANDARD OPERATING PROCEDURE (SOP)\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Effective Date: ${_formattedUtcDate(loc)}\n'
          '## 1. Purpose & Scope\n'
          'Define standardized execution steps across all active branches.\n'
          '## 2. Mandatory Action Checklist\n'
          '- [ ] Verify opening inventory and cash float before shift start\n'
          '- [ ] Record all transactions in TMG POS with accurate customer/payment details\n'
          '- [ ] Obtain Supervisor/Owner approval for restricted overrides\n'
          '- [ ] Complete end-of-shift cash and stock reconciliation',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_contract_02',
      title: 'Employment & Service Agreement',
      category: 'Legal',
      documentType: 'Contract',
      description: 'Region-neutral employment or service contract with compensation in active business currency.',
      tags: ['Contract', 'Legal', 'HR'],
      buildContent: (store, loc) =>
          '# EMPLOYMENT & SERVICE AGREEMENT\n'
          'Employer / Organization: ${store.activeBusiness.bossName}\n'
          'Date: ${_formattedUtcDate(loc)}\n'
          'Compensation Currency: ${loc.currencyCode}\n'
          '## 1. Role & Duties\n'
          'Employee/Contractor agrees to perform assigned branch and operational duties diligently.\n'
          '## 2. Compensation & Tax Terms\n'
          '- Base Compensation: 0.00 ${loc.currencyCode} per period\n'
          '- Tax Treatment: Subject to ${loc.taxLabel} regulations\n'
          '## 3. Confidentiality & System Security\n'
          'All POS credentials, pricing, and client records remain strictly confidential.',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_invoice_03',
      title: 'Commercial Invoice (Currency & Tax Neutral)',
      category: 'Finance',
      documentType: 'Invoice',
      description: 'Multi-currency, configurable-tax commercial invoice template for B2B or retail billing.',
      tags: ['Invoice', 'Finance', 'Billing'],
      buildContent: (store, loc) =>
          '# COMMERCIAL INVOICE\n'
          'Issuer: ${store.activeBusiness.bossName}\n'
          'Issue Date: ${_formattedUtcDate(loc)}\n'
          'Billing Currency: ${loc.currencyCode}\n'
          '## Line Items\n'
          '- Item / Service Description \u2014 Qty: 1 \u2014 Unit Price: 0.00 ${loc.currencyCode}\n'
          '## Totals\n'
          '- Subtotal: 0.00 ${loc.currencyCode}\n'
          '- ${loc.taxLabel} (${loc.taxRatePercent.toStringAsFixed(1)}%): 0.00 ${loc.currencyCode}\n'
          '- Total Due: 0.00 ${loc.currencyCode}',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_procurement_04',
      title: 'Procurement & Purchase Request',
      category: 'Operations',
      documentType: 'Procurement',
      description:
          'Formal supplier restock and capital purchase approval request.',
      tags: ['Procurement', 'Purchasing', 'Operations'],
      buildContent: (store, loc) =>
          '# PROCUREMENT & PURCHASE REQUEST\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Request Date: ${_formattedUtcDate(loc)}\n'
          'Currency: ${loc.currencyCode}\n'
          '## Requested Items\n'
          '- Supplier Name: [Enter Supplier]\n'
          '- Estimated Total Cost: 0.00 ${loc.currencyCode} (excl. ${loc.taxLabel})\n'
          '## Approval Checklist\n'
          '- [ ] Stock levels verified against branch reorder thresholds\n'
          '- [ ] Supplier quote attached and validated',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_minutes_05',
      title: 'Executive Meeting Minutes',
      category: 'Executive',
      documentType: 'Minutes',
      description: 'Structured leadership meeting notes, decisions, and assigned follow-up owners.',
      tags: ['Executive', 'Minutes', 'Governance'],
      buildContent: (store, loc) =>
          '# EXECUTIVE MEETING MINUTES\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Date & Time: ${_formattedUtcDate(loc)}\n'
          '## Key Decisions\n'
          '- Reviewed branch revenue, margin performance, and inventory turnover.\n'
          '## Action Items\n'
          '- [ ] Finalize weekly restock orders\n'
          '- [ ] Audit overdue customer credit balances',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_incident_06',
      title: 'Workplace Incident & Safety Report',
      category: 'Operations',
      documentType: 'Incident Report',
      description: 'Compliance log for operational, safety, equipment, or security incidents.',
      tags: ['Safety', 'Incident', 'Compliance'],
      buildContent: (store, loc) =>
          '# WORKPLACE INCIDENT & SAFETY REPORT\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Reported At: ${_formattedUtcDate(loc)}\n'
          '## 1. Incident Summary\n'
          'Describe what occurred, location/branch, and immediate containment actions.\n'
          '## 2. Corrective & Preventive Actions\n'
          '- [ ] Root cause investigated by Supervisor\n'
          '- [ ] Preventive control added to branch SOP',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_warning_07',
      title: 'Employee Formal Warning Letter',
      category: 'HR',
      documentType: 'Warning Letter',
      description: 'Documented HR disciplinary notice with clear corrective expectations.',
      tags: ['HR', 'Discipline', 'Compliance'],
      buildContent: (store, loc) =>
          '# FORMAL EMPLOYEE WARNING NOTICE\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Date: ${_formattedUtcDate(loc)}\n'
          '## 1. Policy / SOP Violation Details\n'
          'Specify the documented policy breach and date of occurrence.\n'
          '## 2. Required Corrective Action\n'
          'Immediate adherence to company SOPs and PIN/cash handling controls is required.',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_leave_08',
      title: 'Staff Leave & Absence Request Form',
      category: 'HR',
      documentType: 'Leave Request',
      description:
          'Standardized leave application and shift coverage handover record.',
      tags: ['HR', 'Leave', 'Scheduling'],
      buildContent: (store, loc) =>
          '# STAFF LEAVE & ABSENCE REQUEST\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Submitted: ${_formattedUtcDate(loc)}\n'
          '## Leave Details\n'
          '- Leave Type: Annual / Medical / Personal\n'
          '- Coverage Handover Assigned To: [Enter Staff Name]\n'
          '- [ ] Shift roster updated before departure',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_audit_09',
      title: 'Branch Audit & Compliance Checklist',
      category: 'Operations',
      documentType: 'Audit Checklist',
      description: 'Internal control inspection covering cash, stock expiry, tax records, and security.',
      tags: ['Audit', 'Compliance', 'Operations'],
      buildContent: (store, loc) =>
          '# BRANCH AUDIT & COMPLIANCE CHECKLIST\n'
          'Organization: ${store.activeBusiness.bossName}\n'
          'Audit Timestamp: ${_formattedUtcDate(loc)}\n'
          '## Control Verification\n'
          '- [ ] Physical stock matches system inventory valuation (${loc.currencyCode})\n'
          '- [ ] Near-expiry items isolated and discounted/returned\n'
          '- [ ] ${loc.taxLabel} documentation complete and reconciled\n'
          '- [ ] Staff access permissions and PINs reviewed',
    ),
    GlobalDocumentTemplate(
      id: 'tpl_proposal_10',
      title: 'Business Proposal & Expansion Plan',
      category: 'Executive',
      documentType: 'Proposal',
      description: 'Commercial client proposal or branch expansion business case in active currency.',
      tags: ['Executive', 'Proposal', 'Strategy'],
      buildContent: (store, loc) =>
          '# BUSINESS PROPOSAL & EXPANSION PLAN\n'
          'Prepared By: ${store.activeBusiness.bossName}\n'
          'Date: ${_formattedUtcDate(loc)}\n'
          'Financial Currency: ${loc.currencyCode}\n'
          '## 1. Executive Objective\n'
          'Outline commercial deliverables, implementation timeline, and expected ROI.\n'
          '## 2. Investment Summary\n'
          '- Estimated Budget: 0.00 ${loc.currencyCode} (${loc.taxLabel} configured per organization settings)',
    ),
  ];
}

/// Tenant-scoped reusable template stored under businesses/{businessId}/shared_templates.
/// Strictly isolated from platform-wide GlobalDocumentTemplate definitions and other tenants.
class TenantSharedTemplate {
  final String id;
  final String businessId;
  final String title;
  final String category;
  final String documentType;
  final String description;
  final String contentPlainText;
  final List tags;
  final String createdBy;
  final DateTime updatedAtUtc;
  const TenantSharedTemplate({
    required this.id,
    required this.businessId,
    required this.title,
    required this.category,
    required this.documentType,
    required this.description,
    required this.contentPlainText,
    this.tags = const [],
    required this.createdBy,
    required this.updatedAtUtc,
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'businessId': businessId,
    'title': title,
    'category': category,
    'documentType': documentType,
    'description': description,
    'contentPlainText': contentPlainText,
    'tags': tags,
    'createdBy': createdBy,
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
  };
  factory TenantSharedTemplate.fromJson(Map<String, dynamic> map) =>
      TenantSharedTemplate(
        id: (map['id'] ?? '').toString(),
        businessId: (map['businessId'] ?? '').toString(),
        title: (map['title'] ?? '').toString(),
        category: (map['category'] ?? 'General').toString(),
        documentType: (map['documentType'] ?? 'Template').toString(),
        description: (map['description'] ?? '').toString(),
        contentPlainText: (map['contentPlainText'] ?? '').toString(),
        tags: (map['tags'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        createdBy: (map['createdBy'] ?? '').toString(),
        updatedAtUtc:
            (DateTime.tryParse((map['updatedAtUtc'] ?? '').toString()) ??
                    DateTime.now())
                .toUtc(),
      );
}

class TenantSharedTemplateLibrary {
  static final TenantSharedTemplateLibrary instance =
      TenantSharedTemplateLibrary._();
  TenantSharedTemplateLibrary._();
  final List<TenantSharedTemplate> _templates = <TenantSharedTemplate>[];
  List templatesForTenant(TmgUserContext user) {
    final cleanBiz = user.businessId.trim();
    if (cleanBiz.isEmpty ||
        !user.hasPermission(DocumentPermission.viewDocuments)) {
      return const <TenantSharedTemplate>[];
    }
    return _templates
        .where((t) => t.businessId == cleanBiz)
        .toList(growable: false);
  }

  Future<({String? error, TenantSharedTemplate? template})> saveTenantTemplate({
    required TmgUserContext user,
    required String title,
    required String category,
    required String documentType,
    required String contentPlainText,
    String description = '',
    List tags = const [],
  }) async {
    final cleanBiz = user.businessId.trim();
    if (cleanBiz.isEmpty) {
      return (error: 'A valid businessId is required.', template: null);
    }
    if (!user.hasPermission(DocumentPermission.manageTemplates)) {
      return (
        error:
            'Permission denied: ${user.roleCode} cannot manage tenant templates.',
        template: null,
      );
    }
    if (title.trim().isEmpty || contentPlainText.trim().isEmpty) {
      return (
        error: 'Template title and content are required.',
        template: null,
      );
    }
    final nowUtc = DateTime.now().toUtc();
    final tpl = TenantSharedTemplate(
      id: 'stpl_${cleanBiz}_${nowUtc.microsecondsSinceEpoch}',
      businessId: cleanBiz,
      title: title.trim(),
      category: category.trim().isEmpty ? 'General' : category.trim(),
      documentType: documentType.trim().isEmpty
          ? 'Template'
          : documentType.trim(),
      description: description.trim(),
      contentPlainText: contentPlainText.trim(),
      tags: tags,
      createdBy: user.userName,
      updatedAtUtc: nowUtc,
    );
    _templates.insert(0, tpl);
    if (DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty) {
      try {
        final hasActor = await FirebaseAuthGuard.hasActiveLocalActor(
          businessId: cleanBiz,
        );
        if (hasActor) {
          await FirebaseFirestore.instance
              .collection('businesses')
              .doc(cleanBiz)
              .collection('shared_templates')
              .doc(tpl.id)
              .set({
                ...tpl.toJson(),
                'serverUpdatedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
        }
      } catch (_) {}
    }
    return (error: null, template: tpl);
  }
}
