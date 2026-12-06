class DeviceTimelineEvent {
  final String eventId;
  final String category;
  final String title;
  final String details;
  final String actorName;
  final DateTime timestampUtc;

  const DeviceTimelineEvent({
    required this.eventId,
    required this.category,
    required this.title,
    required this.details,
    required this.actorName,
    required this.timestampUtc,
  });
}

class DeviceRegistryEntry {
  final String imeiOrSerial;
  final String companyId;
  final String model;
  final String osLabel;
  final int latestHealthScore;
  final String? assetId;
  final String? latestCertificateId;
  final String? inventoryItemId;
  final bool publishedToMarketplace;
  final String? conditionGrade;
  final double? askingPriceUsd;
  final List<DeviceTimelineEvent> timeline;

  const DeviceRegistryEntry({
    required this.imeiOrSerial,
    required this.companyId,
    required this.model,
    required this.osLabel,
    required this.latestHealthScore,
    this.assetId,
    this.latestCertificateId,
    this.inventoryItemId,
    this.publishedToMarketplace = false,
    this.conditionGrade,
    this.askingPriceUsd,
    required this.timeline,
  });

  DeviceRegistryEntry copyWith({
    int? latestHealthScore,
    String? assetId,
    String? latestCertificateId,
    String? inventoryItemId,
    bool? publishedToMarketplace,
    String? conditionGrade,
    double? askingPriceUsd,
    List<DeviceTimelineEvent>? timeline,
  }) {
    return DeviceRegistryEntry(
      imeiOrSerial: imeiOrSerial,
      companyId: companyId,
      model: model,
      osLabel: osLabel,
      latestHealthScore: latestHealthScore ?? this.latestHealthScore,
      assetId: assetId ?? this.assetId,
      latestCertificateId: latestCertificateId ?? this.latestCertificateId,
      inventoryItemId: inventoryItemId ?? this.inventoryItemId,
      publishedToMarketplace:
          publishedToMarketplace ?? this.publishedToMarketplace,
      conditionGrade: conditionGrade ?? this.conditionGrade,
      askingPriceUsd: askingPriceUsd ?? this.askingPriceUsd,
      timeline: timeline ?? this.timeline,
    );
  }
}
