import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:ytalk/models/chat.dart';
import 'package:ytalk/models/message.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/services/database_service.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/notification_service.dart';
import 'package:ytalk/services/audio_service.dart';
import 'package:ytalk/services/logger_service.dart';
import 'package:ytalk/providers/user_provider.dart';

class ChatProvider extends ChangeNotifier {
  final DatabaseService _databaseService = DatabaseService();
  final NetworkService _networkService = NetworkService();
  final NotificationService _notificationService = NotificationService();
  final AudioService _audioService = AudioService();
  final LoggerService logger = LoggerService.instance;
  late final UserProvider _userProvider;
  final Set<String> _processedMessageIds = <String>{}; // Prevent duplicate processing
  
  StreamSubscription<Message>? _messageSubscription;

  List<Chat> _chats = [];
  Chat? _currentChat;
  List<Message> _currentMessages = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<Chat> get chats => _chats;
  Chat? get currentChat => _currentChat;
  List<Message> get currentMessages => _currentMessages;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  
  // Initialize message listener with UserProvider
  void initialize([UserProvider? userProvider]) async {
    await logger.info('ChatProvider', '🚀 Initializing ChatProvider...');
    
    if (userProvider != null) {
      _userProvider = userProvider;
    }
    
    // CRITICAL: Cancel any existing subscription to prevent duplicates
    _messageSubscription?.cancel();
    
    // Load existing chats first
    await loadChats();
    
    _messageSubscription = _networkService.messageReceived.listen((message) async {
      await logger.info('ChatProvider', '📬 Message received in ChatProvider: "${message.content}" from ${message.senderName}');
      await receiveMessage(message);
    });
    
    await logger.info('ChatProvider', '✅ ChatProvider initialized - listening for messages');
  }
  
  // Cleanup
  @override
  void dispose() {
    _messageSubscription?.cancel();
    super.dispose();
  }

  // Load all chats
  Future<void> loadChats() async {
    _isLoading = true;
    notifyListeners();

    try {
      _chats = await _databaseService.getAllChats();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Failed to load chats: $e';
      debugPrint('Error loading chats: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Create new private chat
  Future<Chat?> createPrivateChat(User participant) async {
    try {
      // Check if chat already exists using deterministic ID
      final currentUserId = _userProvider.currentUser?.id ?? '';
      final expectedChatId = 'private_${([currentUserId, participant.id]..sort()).join('_')}';
      final existingChat = _chats.where((chat) => 
        chat.id == expectedChatId || (chat.isPrivate && chat.participantIds.contains(participant.id))
      ).firstOrNull;
      
      if (existingChat != null) {
        return existingChat;
      }

      // Use deterministic chat ID to prevent duplicates
      final chat = Chat.createPrivateDeterministic(
        myId: currentUserId,
        otherId: participant.id,
        participantName: participant.displayName,
      );

      await _databaseService.insertChat(chat);
      _chats.add(chat);
      notifyListeners();
      
      return chat;
    } catch (e) {
      _errorMessage = 'Failed to create private chat: $e';
      debugPrint('Error creating private chat: $e');
      notifyListeners();
      return null;
    }
  }

  // Create new group chat
  Future<Chat?> createGroupChat({
    required String name,
    required List<User> participants,
    required String creatorId,
  }) async {
    try {
      final participantIds = participants.map((p) => p.id).toList();
      
      final chat = Chat.createGroup(
        name: name,
        participantIds: participantIds,
        creatorId: creatorId,
      );

      await _databaseService.insertChat(chat);
      _chats.add(chat);
      
      // Initialize group chat signaling server if this user is the creator
      final currentUserId = _userProvider.currentUser?.id ?? '';
      if (creatorId == currentUserId) {
        await logger.info('ChatProvider', '🏗️ Starting signaling server for group chat: ${chat.id}');
        final started = await _networkService.startSignalingServer(chat.id);
        if (started) {
          // Fill host info in chat after starting server
          final hostIp = await _networkService.localIpAddress;
          final wsPort = _networkService.signalingPort;
          final updatedChat = chat.copyWith(
            hostIp: hostIp,
            hostPort: wsPort,
          );
          await _databaseService.insertChat(updatedChat);
          // Update chat in memory
          final chatIndex = _chats.indexWhere((c) => c.id == chat.id);
          if (chatIndex != -1) {
            _chats[chatIndex] = updatedChat;
          }
          await logger.info('ChatProvider', '✅ Group chat server started: ${hostIp}:${wsPort}');
          
          // Send invitations to all participants
          await _networkService.sendGroupInvites(updatedChat, participants);
        }
      }
      
      notifyListeners();
      return chat;
    } catch (e) {
      _errorMessage = 'Failed to create group chat: $e';
      debugPrint('Error creating group chat: $e');
      notifyListeners();
      return null;
    }
  }

  // Open chat and load messages
  Future<void> openChat(Chat chat) async {
    _currentChat = chat;
    _isLoading = true;
    notifyListeners();

    try {
      _currentMessages = await _databaseService.getMessagesForChat(chat.id);
      _errorMessage = null;
      
      // Connect to chat if it's a group chat
      if (chat.isGroup && chat.hasHost) {
        await _networkService.connectToChat(chat.hostIp!, chat.hostPort!, chat.id);
      }
    } catch (e) {
      _errorMessage = 'Failed to load messages: $e';
      debugPrint('Error loading messages: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Close current chat
  Future<void> closeChat() async {
    if (_currentChat != null) {
      // Disconnect from chat if connected
      await _networkService.disconnectFromChat(_currentChat!.id);
      
      _currentChat = null;
      _currentMessages = [];
      notifyListeners();
    }
  }

  // Send message
  Future<void> sendMessage({
    required String content,
    required User sender,
    MessageType type = MessageType.text,
    Map<String, dynamic>? metadata,
  }) async {
    if (_currentChat == null) return;

    try {
      final message = Message.create(
        chatId: _currentChat!.id,
        senderId: sender.id,
        senderName: sender.displayName,
        content: content,
        type: type,
        metadata: metadata,
      );

      // Save message locally
      await _databaseService.insertMessage(message);
      _currentMessages.add(message);
      
      // Update chat last activity
      _currentChat = _currentChat!.copyWith(
        lastActivity: DateTime.now(),
        lastMessageId: message.id,
      );
      await _databaseService.insertChat(_currentChat!);
      
      // Update chat in list
      final chatIndex = _chats.indexWhere((c) => c.id == _currentChat!.id);
      if (chatIndex != -1) {
        _chats[chatIndex] = _currentChat!;
      }

      // Play message sent sound
      await AudioService().playNotificationSound(NotificationSound.messageSent);

      notifyListeners();

      // Send message to other participants
      if (_currentChat!.isPrivate) {
        // Find the recipient (exclude current user from participants)
        final currentUserId = _userProvider.currentUser?.id ?? '';
        final recipientId = _currentChat!.participantIds.firstWhere(
          (id) => id != currentUserId,
          orElse: () => _currentChat!.participantIds.first, // fallback
        );
        await logger.info('ChatProvider', '📤 Sending private message to recipient: $recipientId (current user: $currentUserId)');
        await _networkService.sendPrivateMessage(message, recipientId);
      } else {
        await _networkService.sendGroupMessage(message, _currentChat!.id);
      }
      
      // Mark as delivered
      await markMessageDelivered(message.id);
    } catch (e) {
      _errorMessage = 'Failed to send message: $e';
      debugPrint('Error sending message: $e');
      notifyListeners();
    }
  }

  // Send file attachment
  Future<void> sendFileAttachment(String filePath, String fileType) async {
    if (_currentChat == null) return;

    try {
      // Determine message type based on file type
      MessageType messageType;
      if (fileType.startsWith('image/')) {
        messageType = MessageType.image;
      } else {
        messageType = MessageType.file;
      }

      // Create metadata for file
      final fileMetadata = {
        'filePath': filePath,
        'fileName': filePath.split('/').last,
        'fileType': fileType,
        'fileSize': await File(filePath).length(),
      };

      final message = Message.create(
        chatId: _currentChat!.id,
        senderId: _userProvider.currentUser?.id ?? '',
        senderName: _userProvider.currentUser?.displayName ?? 'Unknown',
        content: 'Sent ${messageType == MessageType.image ? 'an image' : 'a file'}: ${fileMetadata['fileName']}',
        type: messageType,
        metadata: fileMetadata,
      );

      await _databaseService.insertMessage(message);
      _currentMessages.add(message);
      
      // Update chat last activity
      _currentChat = _currentChat!.copyWith(
        lastActivity: DateTime.now(),
        lastMessageId: message.id,
      );
      await _databaseService.insertChat(_currentChat!);
      
      // Update chat in list
      final chatIndex = _chats.indexWhere((c) => c.id == _currentChat!.id);
      if (chatIndex != -1) {
        _chats[chatIndex] = _currentChat!;
      }

      await AudioService().playNotificationSound(NotificationSound.messageSent);
      notifyListeners();

        // Send file message to other participants
        if (_currentChat!.isPrivate) {
          // Find the recipient (exclude current user from participants)
          final currentUserId = _userProvider.currentUser?.id ?? '';
          final recipientId = _currentChat!.participantIds.firstWhere(
            (id) => id != currentUserId,
            orElse: () => _currentChat!.participantIds.first, // fallback
          );
          await logger.info('ChatProvider', '📎 Sending file message to recipient: $recipientId');
          await _networkService.sendPrivateMessage(message, recipientId);
        } else {
          await _networkService.sendGroupMessage(message, _currentChat!.id);
        }
      
      await markMessageDelivered(message.id);
    } catch (e) {
      _errorMessage = 'Failed to send file: $e';
      debugPrint('Error sending file: $e');
      notifyListeners();
    }
  }

  // Receive message (called by network service)
  Future<void> receiveMessage(Message message) async {
    try {
      await logger.info('ChatProvider', '📨 Processing received message: "${message.content}" from ${message.senderName}');
      
      // CRITICAL: Prevent multiple message processing for same messageId
      if (_processedMessageIds.contains(message.id)) {
        await logger.warning('ChatProvider', '⚠️ SKIPPING duplicate message processing for: ${message.id}');
        return;
      }
      _processedMessageIds.add(message.id);
      
      // Find existing chat by participant ID (more reliable than chatId for private chats)
      Chat? chat;
      await logger.debug('ChatProvider', '🔍 Looking for chat with sender ID: ${message.senderId}');
      await logger.debug('ChatProvider', '📋 Available chats: ${_chats.map((c) => "${c.id}: ${c.isPrivate ? 'Private' : 'Group'} - Participants: ${c.participantIds}").toList()}');
      
      // Multiple search strategies to find existing chat
      for (final searchStrategy in ['participantId', 'chatId', 'expectedId']) {
        try {
          switch (searchStrategy) {
            case 'participantId':
              chat = _chats.firstWhere(
                (c) => c.isPrivate && c.participantIds.contains(message.senderId),
              );
              await logger.info('ChatProvider', '✅ Found existing PRIVATE chat (by participantId) with ${message.senderName}: ${chat.id}');
              break;
            case 'chatId':
              if (message.chatId.isNotEmpty) {
                chat = _chats.firstWhere((c) => c.id == message.chatId);
                await logger.info('ChatProvider', '✅ Found existing chat (by chatId): ${chat.id}');
              }
              break;
            case 'expectedId':
              final userIds = [_userProvider.currentUser?.id ?? '', message.senderId]..sort();
              final expectedChatId = 'private_${userIds.join('_')}';
              chat = _chats.firstWhere((c) => c.id == expectedChatId);
              await logger.info('ChatProvider', '✅ Found existing chat (by expectedId): ${chat.id}');
              break;
          }
          if (chat != null) break; // Found chat, stop searching
        } catch (e) {
          continue; // Try next search strategy
        }
      }
      
      if (chat == null) {
        await logger.info('ChatProvider', '❌ No existing chat found for ${message.senderName} (sender ID: ${message.senderId})');
      }
      
      if (chat == null) {
        await logger.info('ChatProvider', '📝 Creating new private chat with ${message.senderName}');
        final currentUserId = _userProvider.currentUser?.id ?? '';
        chat = Chat.createPrivateDeterministic(
          myId: currentUserId,
          otherId: message.senderId,
          participantName: message.senderName,
        );
        await _databaseService.insertChat(chat);
        _chats.add(chat);
        await logger.info('ChatProvider', '✅ Created new private chat: ${chat.id}');
      }
      
      // Use the correct chat ID - create new message with correct chatId
      final correctedMessage = Message(
        id: message.id,
        chatId: chat.id,
        senderId: message.senderId,
        senderName: message.senderName,
        content: message.content,
        type: message.type,
        timestamp: message.timestamp,
        isDelivered: message.isDelivered,
        isRead: message.isRead,
        metadata: message.metadata,
      );
      
      // Save message to database
      await _databaseService.insertMessage(correctedMessage);
      await logger.info('ChatProvider', '💾 Message saved to database');
      
      // Update current messages if this chat is open
      bool isCurrentChat = chat != null && _currentChat?.id == chat.id;
      if (isCurrentChat) {
        _currentMessages.add(correctedMessage);
        await logger.info('ChatProvider', '🔄 Added message to current chat display');
      }
      
      // Update chat last activity
      if (chat != null) {
        final chatIndex = _chats.indexWhere((c) => c.id == chat!.id);
        if (chatIndex != -1) {
          _chats[chatIndex] = _chats[chatIndex].copyWith(
            lastActivity: correctedMessage.timestamp,
            lastMessageId: correctedMessage.id,
          );
          await _databaseService.insertChat(_chats[chatIndex]);
        }
      }
      
      // Play sound notification for new messages  
      if (correctedMessage.type != MessageType.system) {
        await AudioService().playNotificationSound(NotificationSound.message);
        await logger.info('ChatProvider', '🔔 Played notification sound');
      }
      
      // Show notification if chat is not currently open
      if (!isCurrentChat && correctedMessage.type != MessageType.system) {
        final sender = User(
          id: correctedMessage.senderId,
          displayName: correctedMessage.senderName,
          createdAt: DateTime.now(),
          lastSeen: DateTime.now(),
        );
        
        await _notificationService.showMessageNotification(
          message: correctedMessage,
          sender: sender,
          isGroupMessage: chat?.isGroup ?? false,
        );
        await logger.info('ChatProvider', '📢 Showed notification');
      }
      
      await logger.info('ChatProvider', '✅ Message processing completed, updating UI');
      notifyListeners();
    } catch (e) {
      await logger.error('ChatProvider', '💥 Error receiving message: $e');
      debugPrint('Error receiving message: $e');
    }
  }

  // Mark message as delivered
  Future<void> markMessageDelivered(String messageId) async {
    try {
      await _databaseService.markMessageDelivered(messageId);
      
      // Update in current messages
      final messageIndex = _currentMessages.indexWhere((m) => m.id == messageId);
      if (messageIndex != -1) {
        _currentMessages[messageIndex] = _currentMessages[messageIndex].copyWith(isDelivered: true);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error marking message as delivered: $e');
    }
  }

  // Mark message as read
  Future<void> markMessageRead(String messageId) async {
    try {
      await _databaseService.markMessageRead(messageId);
      
      // Update in current messages
      final messageIndex = _currentMessages.indexWhere((m) => m.id == messageId);
      if (messageIndex != -1) {
        _currentMessages[messageIndex] = _currentMessages[messageIndex].copyWith(isRead: true);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error marking message as read: $e');
    }
  }

  // Add participant to group chat
  Future<void> addParticipantToGroup(String chatId, User participant) async {
    try {
      final chatIndex = _chats.indexWhere((c) => c.id == chatId);
      if (chatIndex == -1) return;
      
      _chats[chatIndex] = _chats[chatIndex].addParticipant(participant.id);
      await _databaseService.insertChat(_chats[chatIndex]);
      
      // Send system message
      if (_currentChat?.id == chatId) {
        await _addSystemMessage(chatId, '${participant.displayName} joined the chat');
        _currentChat = _chats[chatIndex];
      }
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to add participant: $e';
      debugPrint('Error adding participant: $e');
      notifyListeners();
    }
  }

  // Remove participant from group chat
  Future<void> removeParticipantFromGroup(String chatId, String participantId) async {
    try {
      final chatIndex = _chats.indexWhere((c) => c.id == chatId);
      if (chatIndex == -1) return;
      
      _chats[chatIndex] = _chats[chatIndex].removeParticipant(participantId);
      await _databaseService.insertChat(_chats[chatIndex]);
      
      // Send system message
      if (_currentChat?.id == chatId) {
        await _addSystemMessage(chatId, 'A participant left the chat');
        _currentChat = _chats[chatIndex];
      }
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to remove participant: $e';
      debugPrint('Error removing participant: $e');
      notifyListeners();
    }
  }

  // Add system message
  Future<void> _addSystemMessage(String chatId, String content) async {
    try {
      final message = Message.create(
        chatId: chatId,
        senderId: 'system',
        senderName: 'System',
        content: content,
        type: MessageType.system,
      );
      
      await _databaseService.insertMessage(message);
      _currentMessages.add(message);
    } catch (e) {
      debugPrint('Error adding system message: $e');
    }
  }

  // Delete chat
  Future<void> deleteChat(String chatId) async {
    try {
      await _databaseService.deleteChat(chatId);
      _chats.removeWhere((chat) => chat.id == chatId);
      
      if (_currentChat?.id == chatId) {
        _currentChat = null;
        _currentMessages = [];
      }
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to delete chat: $e';
      debugPrint('Error deleting chat: $e');
      notifyListeners();
    }
  }

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Get unread messages count for chat
  Future<int> getUnreadCount(String chatId) async {
    try {
      return await _databaseService.getUnreadMessagesCount(chatId);
    } catch (e) {
      debugPrint('Error getting unread count: $e');
      return 0;
    }
  }

  // Search messages in current chat
  List<Message> searchMessages(String query) {
    if (query.isEmpty) return _currentMessages;
    
    return _currentMessages.where((message) => 
      message.content.toLowerCase().contains(query.toLowerCase())
    ).toList();
  }
}
