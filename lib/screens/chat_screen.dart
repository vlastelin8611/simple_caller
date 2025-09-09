import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ytalk/providers/chat_provider.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/providers/call_provider.dart';
import 'package:ytalk/models/message.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/services/webrtc_service.dart';
import 'package:ytalk/widgets/message_bubble.dart';
import 'package:ytalk/widgets/chat_input.dart';
import 'package:ytalk/widgets/user_avatar.dart';
import 'package:ytalk/screens/call_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageController = TextEditingController();
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    if (chatProvider.currentChat == null || userProvider.currentUser == null) {
      return;
    }

    _messageController.clear();
    setState(() => _isTyping = false);

    await chatProvider.sendMessage(
      content: message,
      sender: userProvider.currentUser!,
    );

    // Scroll to bottom after sending message
    Future.delayed(const Duration(milliseconds: 100), () {
      _scrollToBottom();
    });
  }

  void _onTypingChanged(String text) {
    final wasTyping = _isTyping;
    final isTyping = text.trim().isNotEmpty;
    
    if (wasTyping != isTyping) {
      setState(() => _isTyping = isTyping);
    }
  }

  void _startCall({required bool isVideo}) async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    
    final chat = chatProvider.currentChat;
    final currentUser = userProvider.currentUser;
    
    if (chat == null || currentUser == null) {
      _showErrorSnackBar('Unable to start call');
      return;
    }

    try {
      if (chat.isPrivate && chat.participantIds.isNotEmpty) {
        // Private call
        final participant = userProvider.getContactById(chat.participantIds.first);
        if (participant == null) {
          _showErrorSnackBar('Contact not found');
          return;
        }

        await callProvider.startCall(
          targetUser: participant,
          callType: isVideo ? CallType.video : CallType.audio,
          chatId: chat.id,
          currentUser: currentUser,
        );

        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const CallScreen()),
          );
        }
      } else if (chat.isGroup) {
        // Group call - get all participants
        final participants = <User>[];
        for (final participantId in chat.participantIds) {
          final participant = userProvider.getContactById(participantId);
          if (participant != null && participant.id != currentUser.id) {
            participants.add(participant);
          }
        }
        
        if (participants.isEmpty) {
          _showErrorSnackBar('No participants available for group call');
          return;
        }

        // Start group call with first participant, others will be added automatically
        await callProvider.startCall(
          targetUser: participants.first,
          callType: isVideo ? CallType.video : CallType.audio,
          chatId: chat.id,
          currentUser: currentUser,
        );

        // Add remaining participants
        for (int i = 1; i < participants.length; i++) {
          await callProvider.addParticipant(participants[i]);
        }

        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const CallScreen()),
          );
        }
      }
    } catch (e) {
      _showErrorSnackBar('Failed to start call: $e');
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showChatInfo() {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final chat = chatProvider.currentChat;

    if (chat == null) return;

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Chat header
                Row(
                  children: [
                    UserAvatar(
                      name: chat.name,
                      size: 50,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chat.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            chat.isGroup 
                              ? '${chat.participantIds.length} participants'
                              : 'Private chat',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 24),
                const Divider(),

                // Participants (for group chats)
                if (chat.isGroup) ...[
                  ListTile(
                    leading: const Icon(Icons.group),
                    title: const Text('Participants'),
                    subtitle: Text('${chat.participantIds.length} members'),
                    onTap: () {
                      _showParticipantsList(chat, userProvider);
                    },
                  ),
                  const Divider(),
                ],

                // Actions
                ListTile(
                  leading: const Icon(Icons.call),
                  title: const Text('Voice Call'),
                  onTap: () {
                    Navigator.pop(context);
                    _startCall(isVideo: false);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.videocam),
                  title: const Text('Video Call'),
                  onTap: () {
                    Navigator.pop(context);
                    _startCall(isVideo: true);
                  },
                ),
                if (chat.isGroup)
                  ListTile(
                    leading: const Icon(Icons.screen_share),
                    title: const Text('Share Screen'),
                    onTap: () {
                      Navigator.pop(context);
                      _startScreenShare();
                    },
                  ),
                
                const Divider(),
                
                // Delete chat
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text('Delete Chat', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(context);
                    _confirmDeleteChat();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteChat() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Chat'),
          content: const Text('Are you sure you want to delete this chat? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final chatProvider = Provider.of<ChatProvider>(context, listen: false);
                if (chatProvider.currentChat != null) {
                  await chatProvider.deleteChat(chatProvider.currentChat!.id);
                  if (mounted) {
                    Navigator.pop(context); // Exit chat screen
                  }
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  void _showParticipantsList(chat, UserProvider userProvider) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: Container(
            constraints: const BoxConstraints(maxHeight: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppBar(
                  title: const Text('Participants'),
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: chat.participantIds.length,
                    itemBuilder: (context, index) {
                      final participantId = chat.participantIds[index];
                      final participant = userProvider.getContactById(participantId);
                      
                      return ListTile(
                        leading: UserAvatar(
                          name: participant?.displayName ?? 'Unknown',
                          size: 40,
                        ),
                        title: Text(participant?.displayName ?? 'Unknown User'),
                        subtitle: Text(participantId),
                        trailing: participant?.isOnline == true 
                          ? const Icon(Icons.circle, color: Colors.green, size: 12)
                          : const Icon(Icons.circle, color: Colors.grey, size: 12),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _startScreenShare() async {
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    
    try {
      if (callProvider.isScreenSharing) {
        await callProvider.stopScreenShare();
        _showSuccessSnackBar('Screen sharing stopped');
      } else {
        await callProvider.startScreenShare();
        _showSuccessSnackBar('Screen sharing started');
        
        // Navigate to call screen if not already there
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CallScreen()),
        );
      }
    } catch (e) {
      _showErrorSnackBar('Failed to toggle screen sharing: $e');
    }
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ChatProvider, UserProvider>(
      builder: (context, chatProvider, userProvider, child) {
        final chat = chatProvider.currentChat;
        final currentUser = userProvider.currentUser;

        if (chat == null || currentUser == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Chat')),
            body: const Center(
              child: Text('Chat not found'),
            ),
          );
        }

        // Get participant info for title
        String chatTitle = chat.name;
        bool isOnline = false;
        
        if (chat.isPrivate && chat.participantIds.isNotEmpty) {
          final participant = userProvider.getContactById(chat.participantIds.first);
          if (participant != null) {
            chatTitle = participant.displayName;
            isOnline = participant.isOnline;
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                UserAvatar(
                  name: chatTitle,
                  size: 35,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chatTitle,
                        style: const TextStyle(fontSize: 16),
                      ),
                      if (chat.isPrivate)
                        Text(
                          isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            fontSize: 12,
                            color: isOnline ? Colors.green : Colors.grey[300],
                          ),
                        )
                      else
                        Text(
                          '${chat.participantIds.length} participants',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[300],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.call),
                onPressed: () => _startCall(isVideo: false),
                tooltip: 'Voice call',
              ),
              IconButton(
                icon: const Icon(Icons.videocam),
                onPressed: () => _startCall(isVideo: true),
                tooltip: 'Video call',
              ),
              IconButton(
                icon: const Icon(Icons.info_outline),
                onPressed: _showChatInfo,
                tooltip: 'Chat info',
              ),
            ],
          ),
          body: Column(
            children: [
              // Messages list
              Expanded(
                child: chatProvider.currentMessages.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: chatProvider.currentMessages.length,
                      itemBuilder: (context, index) {
                        final message = chatProvider.currentMessages[index];
                        final isOwn = message.senderId == currentUser.id;
                        final showSender = !isOwn && chat.isGroup;
                        
                        // Group consecutive messages from same sender
                        bool showAvatar = true;
                        if (index < chatProvider.currentMessages.length - 1) {
                          final nextMessage = chatProvider.currentMessages[index + 1];
                          if (nextMessage.senderId == message.senderId) {
                            showAvatar = false;
                          }
                        }

                        return MessageBubble(
                          message: message,
                          isOwn: isOwn,
                          showSender: showSender,
                          showAvatar: showAvatar && !isOwn,
                        );
                      },
                    ),
              ),
              
              // Input area
              ChatInput(
                controller: _messageController,
                onSend: _sendMessage,
                onTypingChanged: _onTypingChanged,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No messages yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start the conversation by sending a message',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
