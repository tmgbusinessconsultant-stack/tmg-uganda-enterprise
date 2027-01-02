import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';

void main() {
  group('Capability Registry File & Navigation Integrity', () {
    test('1. Every declared screenPath, servicePath, modelPath and testPath exists on disk', () {
      for (final cap in TmgCapabilityRegistry.definitions) {
        expect(
          File(cap.screenPath).existsSync(),
          isTrue,
          reason: 'Missing screenPath ${cap.screenPath} for ${cap.id}',
        );
        for (final svc in cap.servicePaths) {
          expect(
            File(svc).existsSync(),
            isTrue,
            reason: 'Missing servicePath $svc for ${cap.id}',
          );
        }
        for (final mdl in cap.modelPaths) {
          expect(
            File(mdl).existsSync(),
            isTrue,
            reason: 'Missing modelPath $mdl for ${cap.id}',
          );
        }
        for (final tst in cap.testPaths) {
          expect(
            File(tst).existsSync(),
            isTrue,
            reason: 'Missing testPath $tst for ${cap.id}',
          );
        }
      }
    });

    test('2. Every capability routeKey resolves to its exact BosGovernanceGuard pillar', () {
      for (final cap in TmgCapabilityRegistry.definitions) {
        expect(
          BosGovernanceGuard.routePillarRegistry.containsKey(cap.routeKey),
          isTrue,
          reason: 'Unregistered routeKey ${cap.routeKey} in ${cap.id}',
        );
        expect(
          BosGovernanceGuard.pillarForRoute(cap.routeKey),
          equals(cap.pillar),
          reason: 'Pillar mismatch for ${cap.id} on route ${cap.routeKey}',
        );
      }
    });
  });
}
