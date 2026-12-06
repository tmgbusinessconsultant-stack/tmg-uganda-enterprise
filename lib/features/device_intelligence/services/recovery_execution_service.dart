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
    'FASTBOOT_FLASH_OFFICIAL',
    'OFFICIAL_FIRMWARE_INSTALL',
    'OFFICIAL_OS_RECOVERY',
    'AUTHORIZED_FACTORY_RESET',
  };
  static const Set<String> _allowedOfficialPartitions = {
    'boot',
    'recovery',
    'system',
    'vendor',
    'vbmeta',
    'dtbo',
  };
  static Future<RecoveryCommandOutcome> runOfficialWorkflow({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String stationId,
    required String deviceSerial,
    required String workflowType,
    required bool ownerConsentVerified,
    String? officialOtaPackagePath,
    String fastbootPartition = 'recovery',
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
        cmdLabel = 'adb devices (recovery detection)';
        res = await runLocalCommand(adb, ['devices']);
        break;
      case 'FASTBOOT_DETECT':
        cmdLabel = 'fastboot devices';
        res = await runLocalCommand(fb, ['devices']);
        break;
      case 'DOWNLOAD_MODE_DETECT':
        cmdLabel = 'adb devices -l (download/EDL probe)';
        res = await runLocalCommand(adb, ['devices', '-l']);
        break;
      case 'ADB_SIDELOAD':
      case 'OFFICIAL_FIRMWARE_INSTALL':
        final pkg = (officialOtaPackagePath ?? '').trim();
        if (pkg.isEmpty || !localFileExists(pkg)) {
          return RecoveryCommandOutcome(
            executed: false,
            workflowType: wf,
            deviceSerial: deviceSerial,
            commandExecuted: 'adb -s $deviceSerial sideload <official_ota.zip>',
            output: 'Verified & logged. Attach a local signed OEM OTA .zip file to execute adb sideload.',
          );
        }
        cmdLabel = 'adb -s $deviceSerial sideload $pkg';
        res = await runLocalCommand(adb, ['-s', deviceSerial, 'sideload', pkg]);
        break;
      case 'FASTBOOT_FLASH_OFFICIAL':
        final part = fastbootPartition.trim().toLowerCase();
        if (!_allowedOfficialPartitions.contains(part)) {
          throw StateError(
            'SECURITY_POLICY_BLOCK: Partition "$part" is not in the official OEM partition whitelist.',
          );
        }
        final img = (officialOtaPackagePath ?? '').trim();
        if (img.isEmpty || !localFileExists(img)) {
          return RecoveryCommandOutcome(
            executed: false,
            workflowType: wf,
            deviceSerial: deviceSerial,
            commandExecuted:
                'fastboot -s $deviceSerial flash $part <official_image.img>',
            output:
                'Verified & logged. Attach a signed OEM image (.img) to execute fastboot flash $part.',
          );
        }
        cmdLabel = 'fastboot -s $deviceSerial flash $part $img';
        res = await runLocalCommand(fb, [
          '-s',
          deviceSerial,
          'flash',
          part,
          img,
        ]);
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
          'cmd',
          'recovery',
          'wipe-data',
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
                : 'Workflow verified & executed.'),
    );
  }
}
