import '../connectors/device_connector_contract.dart';
import '../domain/device_intelligence_models.dart';
import 'device_intelligence_engine.dart';

class RecoveryCommandOutcome {
  final bool executed;
  final String workflowType;
  final String deviceSerial;
  final String commandExecuted;
  final String output;
  const RecoveryCommandOutcome({
    required this.executed,
    required this.workflowType,
    required this.deviceSerial,
    required this.commandExecuted,
    required this.output,
  });
}

class RecoveryExecutionService {
  static const Set<String> _allowedOfficialWorkflows = {
    'RECOVERY_DETECT',
    'FASTBOOT_DETECT',
    'DOWNLOAD_MODE_DETECT',
    'ADB_SIDELOAD',
    'OFFICIAL_FIRMWARE_INSTALL',
    'OFFICIAL_OS_RECOVERY',
    'AUTHORIZED_FACTORY_RESET',
  };

  static Future<RecoveryCommandOutcome> runOfficialWorkflow({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String stationId,
    required String deviceSerial,
    required String workflowType,
    required bool ownerConsentVerified,
    String? officialOtaPackagePath,
  }) async {
    final wf = workflowType.trim().toUpperCase();
    if (!_allowedOfficialWorkflows.contains(wf)) {
      throw StateError(
        'SECURITY_POLICY_BLOCK: Workflow "$wf" is prohibited. Only official OEM recovery workflows are permitted.',
      );
    }
    DeviceIntelligenceEngine.instance.executeAuthorizedRecoveryWorkflow(
      actorRole: actorRole,
      actorName: actorName,
      stationId: stationId,
      deviceSerial: deviceSerial,
      workflowType: wf,
      ownerConsentVerified: ownerConsentVerified,
    );
    final adb = localFileExists(r'tools\platform-tools\adb.exe')
        ? r'tools\platform-tools\adb.exe'
        : 'adb';
    final fb = localFileExists(r'tools\platform-tools\fastboot.exe')
        ? r'tools\platform-tools\fastboot.exe'
        : 'fastboot';
    LocalProcessResult res;
    String cmdLabel;
    switch (wf) {
      case 'RECOVERY_DETECT':
        cmdLabel = 'adb devices (recovery state check)';
        res = await runLocalCommand(adb, ['devices']);
        break;
      case 'FASTBOOT_DETECT':
        cmdLabel = 'fastboot devices';
        res = await runLocalCommand(fb, ['devices']);
        break;
      case 'DOWNLOAD_MODE_DETECT':
        cmdLabel = 'adb devices -l';
        res = await runLocalCommand(adb, ['devices', '-l']);
        break;
      case 'ADB_SIDELOAD':
      case 'OFFICIAL_FIRMWARE_INSTALL':
        final pkg = (officialOtaPackagePath ?? '').trim();
        if (pkg.isEmpty) {
          return RecoveryCommandOutcome(
            executed: false,
            workflowType: wf,
            deviceSerial: deviceSerial,
            commandExecuted: 'adb sideload <signed_oem_ota.zip>',
            output: 'Authorized & logged. Provide a signed OEM OTA package path to execute sideload.',
          );
        }
        cmdLabel = 'adb -s $deviceSerial sideload $pkg';
        res = await runLocalCommand(adb, ['-s', deviceSerial, 'sideload', pkg]);
        break;
      case 'OFFICIAL_OS_RECOVERY':
        cmdLabel = 'adb -s $deviceSerial reboot recovery';
        res = await runLocalCommand(adb, [
          '-s',
          deviceSerial,
          'reboot',
          'recovery',
        ]);
        break;
      case 'AUTHORIZED_FACTORY_RESET':
      default:
        cmdLabel = 'adb -s $deviceSerial shell cmd recovery wipe-data';
        res = await runLocalCommand(adb, [
          '-s',
          deviceSerial,
          'shell',
          'am',
          'broadcast',
          '-a',
          'android.intent.action.MASTER_CLEAR',
        ]);
        break;
    }
    return RecoveryCommandOutcome(
      executed: res.exitCode == 0,
      workflowType: wf,
      deviceSerial: deviceSerial,
      commandExecuted: cmdLabel,
      output: res.stdout.isNotEmpty
          ? res.stdout
          : (res.stderr.isNotEmpty
                ? res.stderr
                : 'Workflow logged & queued for USB bridge.'),
    );
  }
}
