import 'package:flutter/foundation.dart';

class PlatformBroadcastState {
  final String? bannerMessage;
  final bool isMaintenanceMode;
  final String minSupportedVersion;
  final DateTime updatedAt;

  const PlatformBroadcastState({
    this.bannerMessage,
    this.isMaintenanceMode = false,
    this.minSupportedVersion = '5.3.0',
    required this.updatedAt,
  });
}

class PlatformGovernanceControlService {
  static final ValueNotifier<PlatformBroadcastState> stateNotifier =
      ValueNotifier<PlatformBroadcastState>(
        PlatformBroadcastState(
          bannerMessage: null,
          isMaintenanceMode: false,
          minSupportedVersion: '5.3.0',
          updatedAt: DateTime.now(),
        ),
      );

  static PlatformBroadcastState get current => stateNotifier.value;

  static void resetForTest() {
    stateNotifier.value = PlatformBroadcastState(
      bannerMessage: null,
      isMaintenanceMode: false,
      minSupportedVersion: '5.3.0',
      updatedAt: DateTime.now(),
    );
  }

  static void updateGlobalControls({
    String? bannerMessage,
    bool? isMaintenanceMode,
    String? minSupportedVersion,
  }) {
    final cleanMsg = (bannerMessage ?? '').trim();
    stateNotifier.value = PlatformBroadcastState(
      bannerMessage: cleanMsg.isEmpty ? null : cleanMsg,
      isMaintenanceMode: isMaintenanceMode ?? current.isMaintenanceMode,
      minSupportedVersion:
          (minSupportedVersion ?? current.minSupportedVersion).trim().isEmpty
          ? current.minSupportedVersion
          : (minSupportedVersion ?? current.minSupportedVersion).trim(),
      updatedAt: DateTime.now(),
    );
  }
}
