// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Chat _$ChatFromJson(Map<String, dynamic> json) => Chat(
      id: json['id'] as String,
      name: json['name'] as String,
      type: $enumDecode(_$ChatTypeEnumMap, json['type']),
      participantIds: (json['participantIds'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      creatorId: json['creatorId'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
      lastActivity: DateTime.fromMillisecondsSinceEpoch(json['lastActivity'] as int),
      lastMessageId: json['lastMessageId'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      hostIp: json['hostIp'] as String?,
      hostPort: json['hostPort'] as int?,
    );

Map<String, dynamic> _$ChatToJson(Chat instance) => <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'type': _$ChatTypeEnumMap[instance.type]!,
      'participantIds': instance.participantIds,
      'creatorId': instance.creatorId,
      'createdAt': instance.createdAt.millisecondsSinceEpoch,
      'lastActivity': instance.lastActivity.millisecondsSinceEpoch,
      'lastMessageId': instance.lastMessageId,
      'isActive': instance.isActive,
      'hostIp': instance.hostIp,
      'hostPort': instance.hostPort,
    };

const _$ChatTypeEnumMap = {
  ChatType.private: 'private',
  ChatType.group: 'group',
};

K $enumDecode<K, V>(
  Map<K, V> enumValues,
  Object? source, {
  K? unknownValue,
}) {
  if (source == null) {
    throw ArgumentError(
      'A value must be provided. Supported values: '
      '${enumValues.values.join(', ')}',
    );
  }

  return enumValues.entries.singleWhere(
    (e) => e.value == source,
    orElse: () {
      if (unknownValue == null) {
        throw ArgumentError(
          '`$source` is not one of the supported values: '
          '${enumValues.values.join(', ')}',
        );
      }
      return MapEntry(unknownValue, enumValues.values.first);
    },
  ).key;
}
