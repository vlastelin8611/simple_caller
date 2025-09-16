import 'package:json_annotation/json_annotation.dart';
import 'package:uuid/uuid.dart';

part 'user.g.dart';

@JsonSerializable()
class User {
  final String id;
  final String displayName;
  final String? ipAddress;
  final int? port;
  final DateTime createdAt;
  final DateTime lastSeen;
  final bool isOnline;

  const User({
    required this.id,
    required this.displayName,
    this.ipAddress,
    this.port,
    required this.createdAt,
    required this.lastSeen,
    this.isOnline = false,
  });

  factory User.create({
    required String displayName,
    String? customId,
  }) {
    const uuid = Uuid();
    final now = DateTime.now();
    
    return User(
      id: customId ?? uuid.v4(),
      displayName: displayName,
      createdAt: now,
      lastSeen: now,
      isOnline: true,
    );
  }

  User copyWith({
    String? displayName,
    String? ipAddress,
    int? port,
    DateTime? lastSeen,
    bool? isOnline,
  }) {
    return User(
      id: id,
      displayName: displayName ?? this.displayName,
      ipAddress: ipAddress ?? this.ipAddress,
      port: port ?? this.port,
      createdAt: createdAt,
      lastSeen: lastSeen ?? this.lastSeen,
      isOnline: isOnline ?? this.isOnline,
    );
  }

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
  Map<String, dynamic> toJson() => _$UserToJson(this);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'displayName': displayName,
      'ipAddress': ipAddress,
      'port': port,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastSeen': lastSeen.millisecondsSinceEpoch,
      'isOnline': isOnline ? 1 : 0,
    };
  }

  static User fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] as String,
      displayName: map['displayName'] as String,
      ipAddress: map['ipAddress'] as String?,
      port: map['port'] as int?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      lastSeen: DateTime.fromMillisecondsSinceEpoch(map['lastSeen'] as int),
      isOnline: (map['isOnline'] as int) == 1,
    );
  }

  @override
  String toString() {
    return 'User(id: $id, displayName: $displayName, isOnline: $isOnline)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is User && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
