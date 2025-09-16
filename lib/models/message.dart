import 'package:json_annotation/json_annotation.dart';
import 'package:uuid/uuid.dart';

part 'message.g.dart';

enum MessageType {
  text,
  image,
  file,
  system,
  callInvite,
  callEnd,
}

@JsonSerializable()
class Message {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String content;
  final MessageType type;
  final DateTime timestamp;
  final bool isDelivered;
  final bool isRead;
  final Map<String, dynamic>? metadata;
  final String? uid;

  const Message({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.type,
    required this.timestamp,
    this.isDelivered = false,
    this.isRead = false,
    this.metadata,
    this.uid,
  });

  factory Message.create({
    required String chatId,
    required String senderId,
    required String senderName,
    required String content,
    MessageType type = MessageType.text,
    Map<String, dynamic>? metadata,
  }) {
    const uuid = Uuid();
    return Message(
      id: uuid.v4(),
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      content: content,
      type: type,
      timestamp: DateTime.now(),
      metadata: metadata,
      uid: uuid.v4(), // Unique ID for deduplication
    );
  }

  Message copyWith({
    String? content,
    bool? isDelivered,
    bool? isRead,
    Map<String, dynamic>? metadata,
    String? uid,
  }) {
    return Message(
      id: id,
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      content: content ?? this.content,
      type: type,
      timestamp: timestamp,
      isDelivered: isDelivered ?? this.isDelivered,
      isRead: isRead ?? this.isRead,
      metadata: metadata ?? this.metadata,
      uid: uid ?? this.uid,
    );
  }

  factory Message.fromJson(Map<String, dynamic> json) => _$MessageFromJson(json);
  Map<String, dynamic> toJson() => _$MessageToJson(this);

  // Database mapping according to technical specification field names
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'roomId': chatId, // TS requires roomId field
      'author': senderId, // TS requires author field
      'authorName': senderName,
      'text': content, // TS requires text field
      'type': type.index,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'isDelivered': isDelivered ? 1 : 0,
      'isRead': isRead ? 1 : 0,
      'metadata': metadata != null ? metadata.toString() : null,
      'uid': uid,
    };
  }

  static Message fromMap(Map<String, dynamic> map) {
    return Message(
      id: map['id'] as String,
      chatId: map['roomId'] as String, // Read from roomId field per TS
      senderId: map['author'] as String, // Read from author field per TS
      senderName: map['authorName'] as String,
      content: map['text'] as String, // Read from text field per TS
      type: MessageType.values[map['type'] as int],
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      isDelivered: (map['isDelivered'] as int) == 1,
      isRead: (map['isRead'] as int) == 1,
      metadata: map['metadata'] != null ? {} : null, // Simplified for now
      uid: map['uid'] as String?,
    );
  }

  @override
  String toString() {
    return 'Message(id: $id, content: $content, type: $type)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Message && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
