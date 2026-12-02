# TMG Complete System Blueprint

**Status:** Master target architecture and development reference  
**Scope:** P0 security foundation through future enterprise and ecosystem expansion  
**Authority:** This document defines the target. It does not claim that planned capabilities are implemented, deployed, compliant, or load-tested.

This is the single consolidated architecture reference for TMG. New work must align with this blueprint or propose an explicit, reviewed amendment before implementation. Preserve existing behavior where it is safe; do not preserve insecure behavior for compatibility.

## 1. Platform Vision

### Product positioning

**Run Your Business. Anywhere in the World.**

TMG's target is an intelligent global business operating platform—not a country-specific POS product, a regional accounting package, or a collection of unrelated screens.

### Mission

Provide organizations with secure, tenant-isolated tools to manage business operations, people, sales, inventory, finance, documents, analytics, and integrations from a configurable platform that works across countries, currencies, languages, timezones, industries, and organization structures.

### Global SaaS objectives

- One stable platform with configurable capabilities, not country-specific application forks.
- Tenant isolation enforced in trusted services and storage rules, not by hidden UI controls.
- Global configuration is explicit, versioned, and auditable.
- Offline capabilities are bounded, tenant-scoped, and reconciled safely when connected.
- Enterprise claims are supported by implementation, tests, operational evidence, and applicable reviews.
- Scale from early tenants to large deployments through measured capacity and partitioning, not assumptions.

## 2. Architecture Principles and Change Gate

1. **No client-supplied authority.** Clients may request an operation or select a context; trusted services verify identity, membership, permissions, and lifecycle state.
2. **No cross-tenant access paths.** Tenant-owned records have one authoritative tenant owner. Global/platform data is separately classified and accessed through explicit policy.
3. **No plaintext credentials or production secrets on clients.**
4. **No demo shortcuts in production logic.** Demo tenants, metrics, templates, keys, and integrations must be isolated and clearly identified.
5. **No insecure rollback.** Rollback may disable a capability or restore a secure version; it must not reinstate broad access, plaintext credentials, or direct client secrets.
6. **No new hardcoded country, currency, language, tax, timezone, or industry assumptions.**
7. Prefer a modular platform with stable domain contracts. Do not introduce microservices until a measured operational need justifies their cost.
8. Use bounded reads, idempotent writes, versioned schemas, observable failures, and explicit migration paths.
9. Treat this blueprint as a target—not evidence of implementation or regulatory compliance.

Before any feature is approved, verify:

- Is it globally configurable without a country-specific default?
- Is every request and persisted record tenant-safe?
- Are permissions enforced by a trusted boundary?
- Are queries, writes, and background work bounded and scalable?
- Is user-facing text localizable and timezone-aware?
- Is it auditable, operationally supportable, and enterprise-compatible?
- Does it avoid demo-only behavior and unsupported product claims?

If any answer is no, redesign or explicitly constrain/disable the feature before merge.

## 3. Domain Architecture

Each bounded context owns its domain rules and repository contracts. Cross-domain workflows use application services/events rather than reaching into another feature's screen, Hive box, or private state.

| Domain | Owns | Boundary and key integrations |
|---|---|---|
| **Identity & Access** | Identity linking, sessions, memberships, roles, permissions, account recovery | Authentication providers establish identity; trusted services resolve tenant membership and authorize actions. |
| **Tenant Management** | Tenant profile, lifecycle, owner, policy references, tenant configuration | Owns create, transfer, suspend, recover, merge, delete, retention, and legal-hold workflows. |
| **Billing & Subscription** | Plan catalog versions, entitlements, subscriptions, invoices, renewal and payment state | Server-authoritative prices and entitlements; payment provider adapters verify—not assert—payment outcomes. |
| **Finance** | Accounts, journals, expenses, tax calculations, reconciliations, financial periods | Money values carry currency and precision; finance records are immutable or corrected through traceable adjustments. |
| **Sales** | Quotes, orders, checkout, receipts, returns, discounts | Owns sale lifecycle and references inventory, customer, tax, payment, and finance services through contracts. |
| **Inventory** | Items, stock locations, lots, transfers, adjustments, valuation | Stock changes are idempotent, tenant-scoped, and attributable to an actor and business event. |
| **CRM** | Customers, contacts, activities, consent, opportunities, service history | Customer data stays tenant-scoped, with explicit consent and retention handling. |
| **Procurement** | Suppliers, purchase orders, goods receipt, approvals | Supplier credentials and external supplier access are separately scoped and revocable. |
| **HR & Workforce** | People, assignments, schedules, payroll inputs, workforce records | Sensitive HR/payroll fields use restricted access and configurable local policy. |
| **Documents** | Metadata, versions, workflow, approvals, signatures, retention and sharing | Tenant documents and published platform templates are distinct ownership classes. |
| **Analytics** | Tenant dashboards, aggregates, exports, operational metrics | Queries are bounded; derived data inherits tenant ownership and source permissions. |
| **AI Services** | Gateway, model policy, retrieval, generation, quotas, evaluation | Tenant context and entitlement are resolved server-side; outputs are advisory unless separately approved. |
| **Integrations** | Provider connections, OAuth, API clients, webhooks, sync jobs | Provider-specific adapters implement a stable, versioned integration contract. |
| **Notifications** | Email, push, SMS and in-app delivery preferences and receipts | Channel availability and message templates are tenant-configured and localized. |
| **Audit & Compliance** | Append-only events, evidence exports, retention and legal holds | Critical events are generated at trusted boundaries, not only in the client. |
| **Platform Administration** | Global configuration, provider registries, plan catalog, support and security operations | Separate platform-control plane with restricted, audited administrative access. |

### Application layering

New or migrated feature slices should use:

```text
features/<bounded-context>/
|-- domain/        Entities, value objects, policies
|-- application/   Use cases and repository/service contracts
|-- data/          Firestore, Hive, API adapters and migration mapping
`-- presentation/ Screens and view state
```

The Flutter app is a client, not the authority for tenant security, billing, tax compliance, or privileged state changes. Start with a modular backend and extract independently deployable services only when load, ownership, or reliability evidence supports it.

## 4. Multi-Tenant Architecture

### Isolation model

- Every tenant-owned request is authorized against an authenticated principal and an authoritative membership.
- Every tenant-owned record has an immutable `tenantId` or resides under an unambiguous tenant path.
- Firestore rules and backend services enforce tenant and permission boundaries. A client-supplied `tenantId`, role, branch, or permission is never proof of authority.
- Platform-wide records use separate collections and explicit access rules. Platform administration is not inferred from a tenant role called `ADMIN`.
- Cross-tenant administration is an audited platform operation, not a query shortcut.
- Search, analytics, AI retrieval, exports, background jobs, backups, and support tools apply the same tenant filter.

Initial storage may retain the existing `/businesses/{tenantId}` root for backward compatibility. Memberships and tenant-owned collections should be under that tenant root. A future cell router may map tenants to an isolated data plane without changing the tenant ID or public domain contracts.

### Membership model

A membership is a server-managed relationship between a user and a tenant. It contains:

- User ID and tenant ID
- Active, invited, suspended, or revoked status
- Role reference and permission-policy version
- Optional branch/organizational scope
- Created/updated timestamps and actor attribution
- Invitation, acceptance, and revocation evidence where applicable

Membership lifecycle and role changes are performed by trusted application services. Token claims may cache limited, server-issued context; they are not the source of truth and must have revocation/refresh behavior.

### Permission model

- Separate `platform` permissions from `tenant` permissions.
- Authorize actions (`read`, `create`, `approve`, `export`, `admin`, etc.) against resource and scope.
- Resolve permissions through validated role definitions and tenant membership.
- Keep authorization enforcement in server functions and storage rules; UI gating is supplementary.
- Provide standard role templates as versioned configuration and support custom role definitions through validated grants.
- P0 closes privilege escalation and unsafe access. Full custom-role administration is a later platform foundation capability.

### Organization and branch hierarchy

Target hierarchy:

```text
Platform
`-- Tenant
    |-- Legal entity / subsidiary
    |-- Business unit / division
    |-- Region / operating group (configuration, not a country assumption)
    `-- Branch / site / location
        `-- User assignments and resource scopes
```

Do not force all tenants to use every level. Identifiers remain stable and relationships are explicit. A user can have multiple tenant memberships and different roles/scopes in each.

### Future enterprise structures

Support parent companies, subsidiaries, shared services, multiple legal entities, delegated administrators, external auditors/partners, and cross-entity reporting through explicit grants. Consolidated reports must preserve source tenant/entity and currency provenance. No parent-child relationship automatically grants data access.

## 5. Global Architecture

| Concern | Target design |
|---|---|
| **Currency** | Store an ISO 4217 code with every monetary value. Use currency-aware precision from a maintained standards source; do not assume two decimals. Preserve transaction and settlement currencies. FX conversions record rate, source, timestamp, and policy/version. Never silently default an unknown rate to parity. |
| **Localization** | Stable message keys and translation resources; locale per user with tenant defaults where appropriate; plural/gender/number/date formatting via locale libraries; right-to-left layout tests. UI text is never a business rule. |
| **Timezone** | Persist instants in UTC. Store an IANA timezone preference for display and calendar operations. Business-day boundaries and schedules use an explicit configured timezone, never the device timezone implicitly. |
| **Country** | Use maintained country/address metadata. Country, region/state/province, city, address, and postal code are profile/configuration data. They do not silently select tax, currency, permissions, or product behavior. |
| **Tax** | Use tenant/jurisdiction policies with effective dates, rule versions, transaction context, and auditable tax lines. No universal or implicit rate. A currency does not determine jurisdiction. |
| **Regulatory framework** | Implement jurisdiction-specific adapters/configuration only after review by appropriate domain/legal stakeholders. Maintain version, source, effective dates, test cases, and rollout evidence. Never claim compliance merely because a template or rate exists in code. |
| **Industry** | Store capabilities and terminology as configurable metadata. New industries do not require changing core entity schemas or adding country assumptions. |

### Global data contract

An amount is not a bare `double`: it carries its numeric value, currency code, precision/scale, and relevant transaction context. A date-time is not an implicit local time: it is a UTC instant plus an explicit timezone for display/calendar interpretation. A country or locale is never used as an authorization credential.

Migrations from legacy fields such as UGX-named amounts must map historical values using verified source context. Do not mechanically rename fields or reinterpret existing numbers as another currency.

## 6. Security Architecture

### Authentication and authorization

- Use Firebase Auth initially behind an identity abstraction that can support OIDC/SAML providers later.
- Authentication establishes identity; membership and permission checks establish authority.
- Anonymous sessions are restricted to explicitly limited use cases.
- Owner/platform administration requires an authenticated account and appropriate stronger authentication.
- Backend authorization derives principal, tenant, role, branch, lifecycle state, and entitlement from trusted data.
- Firestore rules are deny-by-default and collection-specific. Avoid wildcard write grants for operational data.

### RBAC and ABAC roadmap

P0 provides a secure server-enforced membership/role boundary. P1 establishes consistent, tenant-scoped role definitions and permission policy. Later ABAC can add validated attributes such as resource ownership, branch scope, approval threshold, data classification, and tenant policy. Client-supplied attributes never grant access.

### Audit trails

Critical events include actor, tenant, UTC time, action, result, resource, request/correlation ID, and relevant before/after values. Device/source/IP may be recorded only when available, necessary, and permitted. Events are append-only for ordinary clients; corrections are new events. Retention and legal holds are explicit policy.

### Data classification

Minimum classes:

- **Public:** approved public product and marketing information.
- **Tenant:** ordinary tenant operational data.
- **Confidential:** customer, financial, commercial, workforce, and business-sensitive data.
- **Restricted:** credentials, signing keys, provider secrets, and specially protected identity data.

Classification informs access, encryption, logging/redaction, export, retention, backup, AI use, and incident response. It does not replace tenant isolation.

### Secret and key management

- Production secrets reside in managed server secret storage, never app assets, source, client storage, Firestore-readable documents, or logs.
- Use separate keys/credentials per environment and provider connection where supported.
- Define key ownership, least privilege, rotation, revocation, audit, and recovery procedures.
- Encryption keys are managed separately from encrypted data; high-risk fields may require envelope encryption based on threat model and platform capability.
- Do not claim a secret is protected until client bundles, local stores, cloud records, and logs have been checked.

### Incident response

Maintain a documented process to detect, triage, contain, investigate, recover, and learn from security incidents. Include credential revocation, tenant access containment, evidence preservation, affected-record identification, communication ownership, and post-incident action tracking. Applicable notification timelines are jurisdiction-specific and require review.

## 7. Data Architecture and Lifecycle

### Core entities

Core records include `User`, `Tenant`, `Membership`, `Role/PermissionPolicy`, `OrganizationUnit`, `Branch`, `Customer`, `Supplier`, `Product/InventoryItem`, `Sale/Receipt`, `FinancialEntry`, `Document`, `IntegrationConnection`, `AuditEvent`, and `AIUsageRecord`.

Each domain owns its authoritative records and exposes stable contracts. Derived analytics and search indexes are rebuildable where feasible and retain source ownership/provenance.

### Ownership rules

- Every tenant-owned record has one tenant owner; child records inherit that tenant boundary.
- Shared templates and platform configuration are explicitly platform-owned.
- External integrations have a tenant owner, provider account reference, scopes, status, and secret reference—not a client-readable secret.
- Background jobs carry a server-verified tenant context and idempotency key.
- No globally unscoped list is an authorization mechanism.

### Tenant lifecycle

Tenant lifecycle states are server-controlled and audited: `provisioning`, `active`, `suspended`, `deletion_pending`, `deleted`, and `merged`. Owner transfer and account recovery are separately authorized workflows; they do not change historical tenant ownership.

- **Creation:** trusted, idempotent creation and initial owner membership.
- **Transfer:** re-authenticated approval and acceptance; stable tenant ID.
- **Suspension:** deny or constrain writes by policy; preserve records and audit evidence.
- **Recovery:** verified identity/ownership recovery; no PIN-only ownership proof.
- **Deletion:** tombstone, review, hold check, staged purge, and recorded completion.
- **Merge:** dry-run, manifest, conflict and identity mapping, resumable migration, provenance retention, and separately authorized source/target approvals.

### Retention, legal hold, backup, archive

- Retention durations are configurable and reviewed; do not invent one global legal period.
- A legal hold blocks purge for covered records and is itself audited.
- Backups are encrypted, access-controlled, tested for restoration, and governed by retention and key-management policy.
- Support tenant-level export/restore where operationally and technically feasible without restoring data into another tenant.
- Archive cold data with ownership, retention, retrieval, and deletion metadata intact.
- A restore or archive retrieval must reapply tenant authorization and data-classification rules.

## 8. AI Architecture

### AI Gateway

All model calls use a server-side AI Gateway with authenticated identity, tenant context, policy, model allowlist, request budgets, provider adapters, quotas, usage metering, error handling, and audit events. Provider keys never reach clients.

### AI permissions, billing, quotas, audit

- Permission is evaluated for the user, tenant, feature, and data class.
- Entitlement and quota are resolved server-side and charged atomically to the tenant/account policy.
- Audit usage metadata (tenant, actor, model/provider, feature, tokens/cost where available, result status, latency) without retaining prompt/response content by default.
- Tenant admins control enabled AI features and data-sharing policy.
- Missing credentials, quota, or provider configuration returns a clear unavailable/limited state; it does not report simulated success.

### Knowledge retrieval and RAG

- Every source document carries tenant/platform ownership and source permissions.
- Retrieval filters by verified tenant and user permission before ranking.
- Tenant embeddings are isolated by tenant namespace or equivalent enforced partition; shared public knowledge is separately curated.
- Ingestion, re-index, correction, and deletion propagate to derived chunks/embeddings.
- Do not train or fine-tune on tenant data without explicit authorization, documented retention, and the necessary contractual/privacy controls.
- Model output is advisory unless a separate authorized workflow validates and commits an action.

### Multi-model support

Use provider-neutral contracts, model policy, per-provider availability, cost controls, and evaluation sets. Failover is allowed only when privacy, residency, and tenant policy permit sending the data to the alternate provider. AI quality, safety, and cost are measured rather than asserted.

## 9. Integration Architecture

### Integration platform

Provide a registry of provider adapters, versioned scopes, tenant-owned connection state, OAuth/token lifecycle, secret references, rate limits, retries, idempotency, monitoring, and revocation. A connector catalog entry is not evidence that the connector is operational.

### Requested providers and target boundaries

| Provider/capability | Target role |
|---|---|
| **Microsoft 365** | Tenant-authorized identity, calendar, file, and notification adapter; use least-privilege delegated scopes. |
| **Google Workspace** | Tenant-authorized identity, files, calendar, and notification adapter with revocable OAuth grants. |
| **Stripe** | Billing/payment adapter with server-side checkout creation, signed webhook verification, idempotency, and reconciliation. |
| **PayPal** | Billing/payment adapter with server-side order creation, webhook verification, and reconciliation. |
| **QuickBooks** | Accounting export/sync adapter with mapping preview, idempotency, and reconciliation. |
| **Xero** | Accounting export/sync adapter with tenant consent and reconciliation. |
| **SAP** | Enterprise adapter boundary for customer-specific mappings, authentication, and asynchronous integration workflows. |
| **Salesforce** | CRM adapter with tenant consent, field mapping, scope controls, and conflict handling. |

### API Gateway and webhooks

The API Gateway authenticates each request, resolves tenant scope, authorizes scopes, applies rate limits and version policy, validates schemas, and writes audit/usage metadata. Public APIs use stable versions and documented error contracts.

Webhooks require endpoint ownership validation, signature verification, replay protection, idempotent processing, bounded retries, delivery logs, and tenant-scoped secrets. SSRF protection and destination validation are required for outbound callbacks. Never count an in-memory counter as a successful external delivery.

## 10. Scalability Architecture

The following are design and test targets, **not present capacity guarantees**.

| Scale target | Architecture and evidence gate |
|---|---|
| **10 tenants** | Shared data plane with strict tenant paths, indexed bounded queries, tenant-aware authorization tests, and basic usage/cost monitoring. |
| **1,000 tenants** | Automated tenant provisioning, per-tenant quotas, paginated streams/queries, chunked writes, asynchronous jobs, workload dashboards, and load tests using realistic skew. |
| **100,000 tenants** | Cell-based data planes, tenant directory/routing, queue partitioning, hot-tenant isolation, automated index/capacity management, and tested regional/residency configuration. |
| **1,000,000+ tenants** | Horizontally scaled cells with independent failure domains, tenant placement/rebalancing, global control plane, shard-aware analytics, per-cell operational SLOs, and continuous capacity/cost tests. Dedicated cells are available for large or specially governed tenants. |

Scale rules:

- Partition by tenant and workload; do not fetch full collections into the client.
- Paginate all growing lists and streams; put limits on request size and fan-out.
- Chunk bulk writes below platform limits; use queues for large or retryable operations.
- Use idempotency keys and outbox/inbox patterns for offline and external integration workflows.
- Use sharded or asynchronous aggregates where a single hot document would become a bottleneck.
- Use a tenant directory/cell router when measured limits justify it; keep tenant IDs and domain APIs stable.
- Load-test tenant skew, hot tenants, restore, deletion, regional outages, and cost—not only average traffic.

Start with the existing Firebase/Firestore foundation where it fits, behind repository and service contracts. Do not promise a million-tenant target until cell design, quotas, costs, and operational tests support it.

## 11. Product Expansion Roadmap

Dependencies are intentional. Feature expansion does not bypass earlier security and data foundations.

### P0 — Security Foundation

- Trusted identity-to-membership authorization; no client-supplied authority.
- Firestore rules and backend permission enforcement.
- Cross-tenant data isolation, including documents and AI retrieval.
- Credential migration, rotation, and removal of plaintext/default paths.
- Authenticated AI gateway and server-side secret/entitlement controls.
- Emulator, security, migration, and staged rollout evidence.
- Tenant lifecycle contracts for creation, transfer, suspension, recovery, deletion, merge, retention, and legal hold.

### P1 — Global Foundation

- Canonical money, ISO currencies, precision, FX provenance, and legacy migration.
- Localization resources, locale resolution, RTL, and formatting.
- UTC storage and explicit IANA timezone rules.
- Standards-based country/address profiles independent of business logic.
- Versioned, configurable tax and regulatory policies with external review.
- Unified role/permission and audit contracts.

### P2 — Enterprise Foundation

- Organization hierarchy, subsidiaries, delegated administration, external auditors.
- Bounded data access, query/index strategy, batching, queues, cost limits, and load tests.
- Tenant lifecycle administration, recovery/restore, retention, and legal hold operations.
- Enterprise API gateway, integration controls, SLOs, incident response, and support tooling.

### P3 — AI Expansion

- Governed AI Gateway, multi-model policy, tenant-scoped RAG, evaluations, forecasting, risk analysis, and approved workflow automation.
- Explicit tenant consent, data retention, model/provider restrictions, and audit for AI use.

### P4 — Ecosystem Expansion

- Marketplace, developer registration, app review/certification, scoped API keys, webhook delivery, partner support, and billing.
- Provider connectors are launched only after end-to-end integration, security, reconciliation, and operational evidence.

## 12. Target End-State Architecture

```text
Web / Mobile / Desktop Clients
  |  localized UI, bounded offline cache, no authority or production secrets
  v
API Gateway / Identity Middleware
  |  verified identity, tenant membership, permissions, rate limits, audit
  +-------------------+----------------------+----------------------+
  v                   v                      v                      v
Tenant Control     Domain Services       AI Gateway          Integration Hub
Plane               Finance / Sales /     Policy / RAG /       OAuth / API /
Lifecycle /         Inventory / CRM /      Quota / Metering     Webhooks
Membership          Documents / HR
  |                   |                      |                      |
  +-------------------+----------------------+----------------------+
                      v
      Tenant-partitioned Data Plane / Cells
      Firestore or equivalent + object storage + queues
      audit store + analytics/warehouse + backup/archive
```

### Mature readiness definition

- **Global deployment:** country, currency, locale, timezone, tax, and regulatory behavior is configured and independently testable.
- **Enterprise readiness:** custom tenant-safe permissions, organization hierarchy, audit, lifecycle, support, recovery, and tested workload capacity are available.
- **Compliance readiness:** claims are limited to independently reviewed jurisdictions and operational controls; no blanket compliance claim.
- **API readiness:** authenticated, versioned, tenant-scoped APIs and real, monitored integrations exist.
- **AI readiness:** governed, measurable, tenant-scoped AI with model/provider controls and honest product language.
- **Marketplace readiness:** partner onboarding, app review, permissions, delivery, billing, revocation, support, and certification are operational—not just represented by screens.

## 13. Current Implementation Status and Evidence Boundaries

This section prevents the target architecture from being mistaken for current product capability. Authoritative Phase 1 verification evidence is maintained in `PHASE_1_CLOSURE_PACKAGE.md`.

### Original P0 Audit Findings vs. Remediated State

- **Phase 1 — Authorization & Tenant Security (Closed / Baseline Frozen at `aa53be4`):**
  - *Original finding:* `issueTenantSession` accepted requested tenant/role values, device revocation failed closed on client batches, and local actor PIN checks read client-readable documents.
  - *Verified remediation:* `issueTenantSession`, `registerTenantDevice`, and `revokeTenantDevice` derive role, permissions, and branch scope strictly from server-managed membership and trusted-device records; local actor PINs are verified exclusively against server-only PBKDF2 double-derived verifiers in `actor_credentials` with Firestore rate limiting; `firestore.rules` enforces `actorSession` claims, active device status, and branch scope.
  - *Verified evidence:* Node `v20.20.2` Auth/Firestore/Functions Emulator suite **10/10 passed**, `flutter analyze` **0 issues**, Flutter security/auth/RBAC suites **29/29 passed**, and independent security re-review **PASSED** (`PHASE_1_CLOSURE_PACKAGE.md`).
- **Phase 2 — Document Isolation & Shared Templates (Closed / Baseline Frozen on `security/p0-authorization`):**
  - *Original finding:* `enterprise_documents` wrote to an un-scoped top-level collection, `KnowledgeBaseService` and `EnterpriseDocumentCenterService` allowed a `biz_001` fallback exception, and `AiDocumentHistoryService` used a shared Hive box.
  - *Verified remediation (see `PHASE_2_CLOSURE_PACKAGE.md`):* Tenant-scoped `businesses/{businessId}/enterprise_documents`, tenant-isolated `businesses/{businessId}/shared_templates`, read-only `/tmg_global_templates`, strict `businessId` + `branchId` checks in `DocumentRepository`/`KnowledgeBaseService`, and partitioned Hive history boxes are implemented, verified (**11/11** Emulator security tests on host Node `v24.20.0`, **4/4** Flutter document isolation tests, **0** `flutter analyze` issues), and **independent Phase 2 security review PASSED**. Node 20 runtime confirmation and existing-document migration dry-run remain open as Phase 5 operational gates.
- **Phase 3 — Credential Security Cleanup (In Progress on `security/p0-authorization`):**
  - Cloud sync actively deletes `bossPin*` and omits worker PIN fields on writes, but existing Firestore documents and local offline credential stores require a reviewed Admin SDK scrub/migration and forced PIN rotation before production cutover.
- **Phase 4 — AI Gateway & Security Layer (Open / Not Started):**
  - The AI proxy in `functions/index.js` and client callers (`tmg_live_ai_service.dart`, `tmg_ai_tools_engine.dart`) still require server-side membership/entitlement verification, quota enforcement, upstream endpoint hardening, and removal of client-held provider keys.
- **Phase 5 — Production Readiness, Migration Rehearsal & Rollout (No-Go / Not Authorized):**
  - No production Firebase Console configuration, tenant ownership inventory, backup/restore drill, Admin SDK backfill dry-run, or staging/production deployment has been executed or authorized.
- **Global & Platform Boundaries:**
  - Currency, FX, market, tax, locale, and timezone migration, end-to-end billing authority, and external compliance/marketplace readiness remain unverified for production claims.

No product or compliance claim may be based on this blueprint alone. A capability is considered available only when its implementation, tests, deployment configuration, operational behavior, and relevant review have been verified.
## 14. Architecture Change Control

This document is the master reference for future development. Amend it when a verified platform constraint or business decision changes the target. Each material change must record:

- The decision and rationale
- Affected domains, tenants, data, and integrations
- Global configurability and tenant-isolation impact
- Migration and rollback strategy
- Security, privacy, audit, and operational risks
- Tests and measurable acceptance criteria
- Which current product claims or roadmap dependencies change

Implementation work should follow the roadmap and report evidence phase by phase. New architecture direction must not be introduced implicitly by an individual feature.
