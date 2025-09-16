import 'package:json_annotation/json_annotation.dart';
import 'package:uuid/uuid.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/models/message.dart';

part 'chat.g.dart';

enum ChatType {
  private,
  group,
}

@JsonSerializable()
class Chat {
  final String id;
  final String name;
  final ChatType type;
  final List<String> participantIds;
  final String? creatorId;
  final DateTime createdAt;
  final DateTime lastActivity;
  final String? lastMessageId;
  final bool isActive;
  final String? hostIp;
  final int? hostPort;

  const Chat({
    required this.id,
    required this.name,
    required this.type,
    required this.participantIds,
    this.creatorId,
    required this.createdAt,
    required this.lastActivity,
    this.lastMessageId,
    this.isActive = true,
    this.hostIp,
    this.hostPort,
  });

  factory Chat.createPrivate({
    required String participantId,
    required String participantName,
  }) {
    const uuid = Uuid();
    final now = DateTime.now();
    
    return Chat(
      id: uuid.v4(),
      name: participantName,
      type: ChatType.private,
      participantIds: [participantId],
      createdAt: now,
      lastActivity: now,
    );
  }

  factory Chat.createPrivateDeterministic({
    required String myId,
    required String otherId,
    required String participantName,
  }) {
    final ids = [myId, otherId]..sort();
    final deterministicId = 'private_${ids.join('_')}';
    final now = DateTime.now();
    
    return Chat(
      id: deterministicId,
      name: participantName,
      type: ChatType.private,
      participantIds: ids, // ОБА участника!
      createdAt: now,
      lastActivity: now,
    );
  }

  factory Chat.createGroup({
    required String name,
    required List<String> participantIds,
    required String creatorId,
    String? hostIp,
    int? hostPort,
  }) {
    const uuid = Uuid();
    final now = DateTime.now();
    
    return Chat(
      id: uuid.v4(),
      name: name,
      type: ChatType.group,
      participantIds: participantIds,
      creatorId: creatorId,
      createdAt: now,
      lastActivity: now,
      hostIp: hostIp,
      hostPort: hostPort,
    );
  }

  Chat copyWith({
    String? name,
    List<String>? participantIds,
    DateTime? lastActivity,
    String? lastMessageId,
    bool? isActive,
    String? hostIp,
    int? hostPort,
  }) {
    return Chat(
      id: id,
      name: name ?? this.name,
      type: type,
      participantIds: participantIds ?? this.participantIds,
      creatorId: creatorId,
      createdAt: createdAt,
      lastActivity: lastActivity ?? this.lastActivity,
      lastMessageId: lastMessageId ?? this.lastMessageId,
      isActive: isActive ?? this.isActive,
      hostIp: hostIp ?? this.hostIp,
      hostPort: hostPort ?? this.hostPort,
    );
  }

  Chat addParticipant(String participantId) {
    if (participantIds.contains(participantId)) {
      return this;
    }
    
    return copyWith(
      participantIds: [...participantIds, participantId],
      lastActivity: DateTime.now(),
    );
  }

  Chat removeParticipant(String participantId) {
    if (!participantIds.contains(participantId)) {
      return this;
    }
    
    final newParticipants = participantIds.where((id) => id != participantId).toList();
    return copyWith(
      participantIds: newParticipants,
      lastActivity: DateTime.now(),
    );
  }

  bool get isGroup => type == ChatType.group;
  bool get isPrivate => type == ChatType.private;
  bool get hasHost => hostIp != null && hostPort != null;

  factory Chat.fromJson(Map<String, dynamic> json) => _$ChatFromJson(json);
  Map<String, dynamic> toJson() => _$ChatToJson(this);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.index,
      'participantIds': participantIds.join(','),
      'creatorId': creatorId,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastActivity': lastActivity.millisecondsSinceEpoch,
      'lastMessageId': lastMessageId,
      'isActive': isActive ? 1 : 0,
      'hostIp': hostIp,
      'hostPort': hostPort,
    };
  }

  static Chat fromMap(Map<String, dynamic> map) {
    return Chat(
      id: map['id'] as String,
      name: map['name'] as String,
      type: ChatType.values[map['type'] as int],
      participantIds: (map['participantIds'] as String).split(','),
      creatorId: map['creatorId'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      lastActivity: DateTime.fromMillisecondsSinceEpoch(map['lastActivity'] as int),
      lastMessageId: map['lastMessageId'] as String?,
      isActive: (map['isActive'] as int) == 1,
      hostIp: map['hostIp'] as String?,
      hostPort: map['hostPort'] as int?,
    );
  }

  @override
  String toString() {
    return 'Chat(id: $id, name: $name, type: $type, participants: ${participantIds.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Chat && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
