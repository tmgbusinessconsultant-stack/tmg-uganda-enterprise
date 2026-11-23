import 'package:hive/hive.dart';

@HiveType(typeId: 40)
class AiHistoryItem extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String toolSlug;

  @HiveField(2)
  final String toolTitle;

  @HiveField(3)
  final String output;

  @HiveField(4)
  final String prompt;

  @HiveField(5)
  final bool usedLiveGemini;

  @HiveField(6)
  final bool favourite;

  @HiveField(7)
  final DateTime createdAt;

  @HiveField(8)
  final String currencyCode;

  @HiveField(9)
  final String status;

  @HiveField(10)
  final int version;

  @HiveField(11)
  final DateTime? updatedAt;

  AiHistoryItem({
    required this.id,
    required this.toolSlug,
    required this.toolTitle,
    required this.output,
    required this.prompt,
    required this.usedLiveGemini,
    this.favourite = false,
    required this.createdAt,
    this.currencyCode = 'USD',
    this.status = 'DRAFT',
    this.version = 1,
    this.updatedAt,
  });

  DateTime get effectiveUpdatedAt => updatedAt ?? createdAt;

  String get marketLabel => currencyCode == 'UGX' ? 'Uganda' : 'Global';

  AiHistoryItem copyWith({
    String? id,
    String? toolSlug,
    String? toolTitle,
    String? output,
    String? prompt,
    bool? usedLiveGemini,
    bool? favourite,
    DateTime? createdAt,
    String? currencyCode,
    String? status,
    int? version,
    DateTime? updatedAt,
  }) {
    return AiHistoryItem(
      id: id ?? this.id,
      toolSlug: toolSlug ?? this.toolSlug,
      toolTitle: toolTitle ?? this.toolTitle,
      output: output ?? this.output,
      prompt: prompt ?? this.prompt,
      usedLiveGemini: usedLiveGemini ?? this.usedLiveGemini,
      favourite: favourite ?? this.favourite,
      createdAt: createdAt ?? this.createdAt,
      currencyCode: currencyCode ?? this.currencyCode,
      status: status ?? this.status,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class AiHistoryItemAdapter extends TypeAdapter<AiHistoryItem> {
  @override
  final int typeId = 40;

  @override
  AiHistoryItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AiHistoryItem(
      id: fields[0] as String,
      toolSlug: fields[1] as String,
      toolTitle: fields[2] as String,
      output: fields[3] as String,
      prompt: fields[4] as String,
      usedLiveGemini: fields[5] as bool,
      favourite: (fields[6] as bool?) ?? false,
      createdAt: fields[7] as DateTime,
      currencyCode: (fields[8] as String?) ?? 'USD',
      status: (fields[9] as String?) ?? 'DRAFT',
      version: (fields[10] as int?) ?? 1,
      updatedAt: fields[11] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, AiHistoryItem obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.toolSlug)
      ..writeByte(2)
      ..write(obj.toolTitle)
      ..writeByte(3)
      ..write(obj.output)
      ..writeByte(4)
      ..write(obj.prompt)
      ..writeByte(5)
      ..write(obj.usedLiveGemini)
      ..writeByte(6)
      ..write(obj.favourite)
      ..writeByte(7)
      ..write(obj.createdAt)
      ..writeByte(8)
      ..write(obj.currencyCode)
      ..writeByte(9)
      ..write(obj.status)
      ..writeByte(10)
      ..write(obj.version)
      ..writeByte(11)
      ..write(obj.updatedAt);
  }
}
