import 'package:flutter/material.dart';
import 'package:ytalk/models/message.dart';
import 'package:ytalk/widgets/user_avatar.dart';
import 'package:ytalk/theme/app_theme.dart';

class MessageBubble extends StatelessWidget {
  final Message message;
  final bool isOwn;
  final bool showSender;
  final bool showAvatar;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isOwn,
    this.showSender = false,
    this.showAvatar = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Avatar for incoming messages in group chats
          if (!isOwn && showAvatar)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: UserAvatar(
                name: message.senderName,
                size: 28,
              ),
            )
          else if (!isOwn)
            const SizedBox(width: 36), // Space for alignment when no avatar

          // Message content
          Expanded(
            child: Column(
              crossAxisAlignment: isOwn 
                ? CrossAxisAlignment.end 
                : CrossAxisAlignment.start,
              children: [
                // Sender name for group chats
                if (showSender && !isOwn)
                  Padding(
                    padding: const EdgeInsets.only(left: 16, bottom: 4),
                    child: Text(
                      message.senderName,
                      style: AppTheme.senderNameStyle.copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ),

                // Message bubble
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.75,
                  ),
                  margin: isOwn 
                    ? const EdgeInsets.only(left: 50)
                    : const EdgeInsets.only(right: 50),
                  child: _buildMessageContent(context, isDark),
                ),
              ],
            ),
          ),

          // Spacer for alignment
          if (isOwn) const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildMessageContent(BuildContext context, bool isDark) {
    switch (message.type) {
      case MessageType.text:
        return _buildTextMessage(context, isDark);
      case MessageType.system:
        return _buildSystemMessage(context);
      case MessageType.callInvite:
        return _buildCallMessage(context, 'Call started');
      case MessageType.callEnd:
        return _buildCallMessage(context, 'Call ended');
      default:
        return _buildTextMessage(context, isDark);
    }
  }

  Widget _buildTextMessage(BuildContext context, bool isDark) {
    return Container(
      decoration: isOwn
        ? AppTheme.ownMessageBubble
        : isDark 
          ? AppTheme.darkOtherMessageBubble
          : AppTheme.otherMessageBubble,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Message text
          Text(
            message.content,
            style: isOwn
              ? AppTheme.messageTextStyle
              : isDark
                ? AppTheme.otherMessageTextStyleDark
                : AppTheme.otherMessageTextStyle,
          ),
          
          const SizedBox(height: 4),
          
          // Timestamp and status
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatTime(message.timestamp),
                style: isOwn
                  ? AppTheme.timestampStyle.copyWith(
                      color: Colors.white.withOpacity(0.7),
                    )
                  : isDark 
                    ? AppTheme.timestampStyleDark
                    : AppTheme.timestampStyle,
              ),
              
              if (isOwn) ...[
                const SizedBox(width: 4),
                Icon(
                  message.isDelivered 
                    ? Icons.done_all
                    : Icons.done,
                  size: 14,
                  color: message.isRead 
                    ? Colors.blue[200]
                    : Colors.white.withOpacity(0.7),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSystemMessage(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        message.content,
        style: TextStyle(
          color: Colors.grey[700],
          fontSize: 12,
          fontStyle: FontStyle.italic,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildCallMessage(BuildContext context, String action) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.green[100],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green[300]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.call,
            size: 16,
            color: Colors.green[700],
          ),
          const SizedBox(width: 8),
          Text(
            action,
            style: TextStyle(
              color: Colors.green[700],
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTime(message.timestamp),
            style: TextStyle(
              color: Colors.green[600],
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${dateTime.day}/${dateTime.month} ${_formatTimeOfDay(dateTime)}';
    } else {
      return _formatTimeOfDay(dateTime);
    }
  }

  String _formatTimeOfDay(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
