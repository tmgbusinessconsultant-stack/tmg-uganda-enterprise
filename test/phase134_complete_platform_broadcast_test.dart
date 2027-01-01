import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/governance/platform_governance_control_service.dart';

void main() {
  setUp(() {
    PlatformGovernanceControlService.resetForTest();
  });
  test('PlatformGovernanceControlService updates and clears global broadcast banner & version', () {
    expect(PlatformGovernanceControlService.current.bannerMessage, isNull);
    PlatformGovernanceControlService.updateGlobalControls(
      bannerMessage: 'Scheduled server maintenance at 02:00 UTC',
      minSupportedVersion: '5.3.0',
    );
    expect(
      PlatformGovernanceControlService.current.bannerMessage,
      'Scheduled server maintenance at 02:00 UTC',
    );
    expect(
      PlatformGovernanceControlService.current.minSupportedVersion,
      '5.3.0',
    );
    PlatformGovernanceControlService.updateGlobalControls(bannerMessage: '');
    expect(PlatformGovernanceControlService.current.bannerMessage, isNull);
  });
}
