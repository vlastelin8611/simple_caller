// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

User _$UserFromJson(Map<String, dynamic> json) => User(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      ipAddress: json['ipAddress'] as String?,
      port: json['port'] as int?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
      lastSeen: DateTime.fromMillisecondsSinceEpoch(json['lastSeen'] as int),
      isOnline: json['isOnline'] as bool? ?? false,
    );

Map<String, dynamic> _$UserToJson(User instance) => <String, dynamic>{
      'id': instance.id,
      'displayName': instance.displayName,
      'ipAddress': instance.ipAddress,
      'port': instance.port,
      'createdAt': instance.createdAt.millisecondsSinceEpoch,
      'lastSeen': instance.lastSeen.millisecondsSinceEpoch,
      'isOnline': instance.isOnline,
    };
