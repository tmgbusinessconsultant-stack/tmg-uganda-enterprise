import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/governance/operational_readiness_service.dart';

void main() {
  group(
    'P6.5 - P6.10 Enterprise Operational Readiness & Security Assurance',
    () {
      test('P6.5 Compliance Program: ControlTask lifecycle, evidence binding & readiness score', () {
        final tracker = ComplianceProgramTracker();
        final t1 = tracker.createTask(
          tenantId: 'tenant_qa',
          framework: 'QATAR_PDPPL',
          controlCode: 'PDPPL-ART-14',
          title: 'Cross-border transfer encryption & retention verification',
          ownerUid: 'uid_dpo',
          dueDate: DateTime(2026, 12, 31),
        );
        final t2 = tracker.createTask(
          tenantId: 'tenant_qa',
          framework: 'SOC2',
          controlCode: 'CC6.1',
          title: 'Quarterly RBAC & external guest grant review',
          ownerUid: 'uid_ciso',
          dueDate: DateTime(2026, 12, 31),
        );
        expect(tracker.readinessPercentage('tenant_qa'), 0.0);
        expect(
          () => tracker.verifyTask(
            tenantId: 'tenant_qa',
            taskId: t1.id,
            verifierUid: 'uid_auditor',
          ),
          throwsStateError,
        );
        tracker.attachEvidence(
          tenantId: 'tenant_qa',
          taskId: t1.id,
          documentId: 'doc_evidence_bundle_01',
        );
        final verified1 = tracker.verifyTask(
          tenantId: 'tenant_qa',
          taskId: t1.id,
          verifierUid: 'uid_auditor',
        );
        expect(verified1.status, 'verified');
        expect(tracker.readinessPercentage('tenant_qa'), 50.0);
        expect(t2.status, 'pending');
      });
      test('P6.6 Magic-Link Brute-Force Rate Limiter blocks after threshold and resets on success', () {
        final limiter = MagicLinkRateLimiter(
          maxAttempts: 3,
          window: const Duration(minutes: 15),
        );
        final t0 = DateTime(2026, 12, 3, 14, 0);
        limiter.recordFailedAttempt('guest@partner.example', now: t0);
        limiter.recordFailedAttempt(
          'guest@partner.example',
          now: t0.add(const Duration(minutes: 1)),
        );
        expect(
          limiter.isBlocked(
            'guest@partner.example',
            now: t0.add(const Duration(minutes: 2)),
          ),
          isFalse,
        );
        limiter.recordFailedAttempt(
          'guest@partner.example',
          now: t0.add(const Duration(minutes: 2)),
        );
        expect(
          limiter.isBlocked(
            'guest@partner.example',
            now: t0.add(const Duration(minutes: 3)),
          ),
          isTrue,
        );
        limiter.reset('guest@partner.example');
        expect(
          limiter.isBlocked(
            'guest@partner.example',
            now: t0.add(const Duration(minutes: 4)),
          ),
          isFalse,
        );
      });
      test('P6.7 Runtime Environment & Secrets Config blocks insecure prod settings and redacts secrets', () {
        const badProd = RuntimeEnvironmentConfig(
          environment: 'production',
          apiBaseUrl: 'http://localhost:3000',
          firebaseProjectId: 'tmg-prod',
          signingSecret: 'dev-secret-key-1234567890',
          useLocalEmulators: true,
        );
        final errors = badProd.validate();
        expect(errors.length, greaterThanOrEqualTo(3));
        const goodProd = RuntimeEnvironmentConfig(
          environment: 'production',
          apiBaseUrl: 'https://tmgbusinessconsulting.com',
          firebaseProjectId: 'tmg-enterprise-prod',
          signingSecret: 'prod_9f8e7d6c5b4a39281716059483726150',
        );
        expect(goodProd.validate(), isEmpty);
        expect(goodProd.toRedactedMap()['signingSecret'], '***REDACTED***');
      });
      test(
        'P6.8 Monitoring & Observability tracks p95 latency and SLO health',
        () {
          final telemetry = GovernanceTelemetryService();
          for (final ms in [120, 180, 210, 240]) {
            telemetry.recordLatency('compliance_pack_export', ms);
          }
          expect(
            telemetry.p95LatencyMs('compliance_pack_export'),
            lessThanOrEqualTo(240),
          );
          expect(telemetry.isSloHealthy(maxP95Ms: 300, maxErrors: 0), isTrue);
          telemetry.recordError('offline_sync');
          expect(telemetry.isSloHealthy(maxP95Ms: 300, maxErrors: 0), isFalse);
        },
      );
      test('P6.9 Disaster Recovery Snapshot verifies SHA-256 checksum and detects tampering', () {
        final dr = DisasterRecoverySnapshotService();
        final snap = dr.createSnapshot(
          tenantId: 'tenant_qa',
          state: {
            'documents': ['doc_1', 'doc_2'],
            'auditHeadHash': 'abc123def456',
          },
        );
        final restored = dr.verifyAndRestore(snap);
        expect(restored['auditHeadHash'], 'abc123def456');
        final tampered = VerifiedTenantSnapshot(
          tenantId: snap.tenantId,
          capturedAt: snap.capturedAt,
          payloadJson: '{"documents":["doc_1"],"auditHeadHash":"forged"}',
          sha256Checksum: snap.sha256Checksum,
        );
        expect(() => dr.verifyAndRestore(tampered), throwsStateError);
      });
      test('P6.10 Security Rules Simulator enforces tenant isolation, guest grants & legal hold', () {
        final rules = SecurityRulesSimulator();
        expect(
          rules
              .evaluateDocumentAccess(
                authUid: 'uid_other',
                authTenantId: 'tenant_b',
                isExternalGuest: false,
                roles: {'administrator'},
                resourceTenantId: 'tenant_a',
                operation: 'read',
                legalHoldActive: false,
              )
              .allowed,
          isFalse,
        );
        expect(
          rules
              .evaluateDocumentAccess(
                authUid: 'ext_counsel',
                authTenantId: 'tenant_a',
                isExternalGuest: true,
                roles: const {},
                resourceTenantId: 'tenant_a',
                operation: 'read',
                legalHoldActive: false,
                hasValidShareGrant: true,
              )
              .allowed,
          isTrue,
        );
        expect(
          rules
              .evaluateDocumentAccess(
                authUid: 'uid_admin',
                authTenantId: 'tenant_a',
                isExternalGuest: false,
                roles: {'administrator'},
                resourceTenantId: 'tenant_a',
                operation: 'delete',
                legalHoldActive: true,
              )
              .allowed,
          isFalse,
        );
      });
    },
  );
}
