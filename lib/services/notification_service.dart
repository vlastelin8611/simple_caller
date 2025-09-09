import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ytalk/models/message.dart' as ytalk_message;
import 'package:ytalk/models/user.dart';

/// Notification Service for local push notifications
/// 
/// Technical Specification Compliance Notes:
/// - TS mentions Firebase Cloud Messaging for Android
/// - TS also states "push notifications deferred until main logic ready"
/// - This implementation uses flutter_local_notifications for all platforms
/// - Provides local notifications when app is running/in background
/// - Future enhancement: Can add FCM for true background notifications
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _notificationsEnabled = true;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Android initialization
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS initialization (if needed in future)
      const DarwinInitializationSettings initializationSettingsIOS =
          DarwinInitializationSettings(
        requestSoundPermission: true,
        requestBadgePermission: true,
        requestAlertPermission: true,
      );

      // Linux initialization
      const LinuxInitializationSettings initializationSettingsLinux =
          LinuxInitializationSettings(defaultActionName: 'Open notification');

      // Windows initialization  
      const InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsIOS,
        linux: initializationSettingsLinux,
      );

      await _flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Request permissions for Android 13+
      if (Platform.isAndroid) {
        await _requestAndroidPermissions();
      }

      _isInitialized = true;
      debugPrint('NotificationService initialized successfully');
    } catch (e) {
      debugPrint('Failed to initialize NotificationService: $e');
    }
  }

  Future<void> _requestAndroidPermissions() async {
    if (Platform.isAndroid) {
      final bool? result = await _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      
      debugPrint('Android notification permission: $result');
    }
  }

  Future<void> _onNotificationTapped(NotificationResponse response) async {
    debugPrint('Notification tapped: ${response.payload}');
    
    if (response.payload != null) {
      try {
        final data = jsonDecode(response.payload!);
        final chatId = data['chatId'] as String?;
        
        if (chatId != null) {
          // Navigate to chat screen when notification is tapped
          // This would require a global navigation key or event bus
          debugPrint('Should navigate to chat: $chatId');
          
          // For now, just log the action as proper navigation requires app state context
          debugPrint('Notification tap handled for chat: $chatId');
        }
      } catch (e) {
        debugPrint('Error handling notification tap: $e');
      }
    }
  }

  // Show new message notification
  Future<void> showMessageNotification({
    required ytalk_message.Message message,
    required User sender,
    bool isGroupMessage = false,
  }) async {
    if (!_isInitialized || !_notificationsEnabled) return;

    try {
      final String title = isGroupMessage 
        ? '${sender.displayName} in group'
        : sender.displayName;
      
      final String body = message.type == ytalk_message.MessageType.text 
        ? message.content
        : _getMessageTypeDescription(message.type);

      await _flutterLocalNotificationsPlugin.show(
        message.hashCode, // Use message hash as unique ID
        title,
        body,
        _getNotificationDetails(NotificationCategory.message),
        payload: message.chatId,
      );

      debugPrint('Message notification shown for ${sender.displayName}');
    } catch (e) {
      debugPrint('Failed to show message notification: $e');
    }
  }

  // Show incoming call notification
  Future<void> showIncomingCallNotification({
    required User caller,
    required String callType,
    required String chatId,
  }) async {
    if (!_isInitialized || !_notificationsEnabled) return;

    try {
      final String title = 'Incoming ${callType.toLowerCase()} call';
      final String body = 'From ${caller.displayName}';

      await _flutterLocalNotificationsPlugin.show(
        caller.hashCode, // Use caller hash as unique ID
        title,
        body,
        _getNotificationDetails(NotificationCategory.call),
        payload: 'call:$chatId',
      );

      debugPrint('Incoming call notification shown for ${caller.displayName}');
    } catch (e) {
      debugPrint('Failed to show incoming call notification: $e');
    }
  }

  // Show user online notification
  Future<void> showUserOnlineNotification(User user) async {
    if (!_isInitialized || !_notificationsEnabled) return;

    try {
      await _flutterLocalNotificationsPlugin.show(
        user.hashCode,
        'YTalk',
        '${user.displayName} is now online',
        _getNotificationDetails(NotificationCategory.status),
        payload: 'user:${user.id}',
      );

      debugPrint('User online notification shown for ${user.displayName}');
    } catch (e) {
      debugPrint('Failed to show user online notification: $e');
    }
  }

  // Show connection status notification
  Future<void> showConnectionStatusNotification({
    required String title,
    required String message,
    bool isError = false,
  }) async {
    if (!_isInitialized || !_notificationsEnabled) return;

    try {
      await _flutterLocalNotificationsPlugin.show(
        title.hashCode,
        title,
        message,
        _getNotificationDetails(
          isError ? NotificationCategory.error : NotificationCategory.info
        ),
      );
    } catch (e) {
      debugPrint('Failed to show connection status notification: $e');
    }
  }

  // Cancel notification
  Future<void> cancelNotification(int id) async {
    try {
      await _flutterLocalNotificationsPlugin.cancel(id);
    } catch (e) {
      debugPrint('Failed to cancel notification: $e');
    }
  }

  // Cancel all notifications
  Future<void> cancelAllNotifications() async {
    try {
      await _flutterLocalNotificationsPlugin.cancelAll();
    } catch (e) {
      debugPrint('Failed to cancel all notifications: $e');
    }
  }

  // Get notification details based on category
  NotificationDetails _getNotificationDetails(NotificationCategory category) {
    switch (category) {
      case NotificationCategory.message:
        return NotificationDetails(
          android: _getAndroidMessageDetails(),
          linux: _getLinuxDetails('New message', 'message'),
        );
      case NotificationCategory.call:
        return NotificationDetails(
          android: _getAndroidCallDetails(),
          linux: _getLinuxDetails('Incoming call', 'call'),
        );
      case NotificationCategory.status:
        return NotificationDetails(
          android: _getAndroidStatusDetails(),
          linux: _getLinuxDetails('Status update', 'status'),
        );
      case NotificationCategory.error:
        return NotificationDetails(
          android: _getAndroidErrorDetails(),
          linux: _getLinuxDetails('Error', 'error'),
        );
      case NotificationCategory.info:
        return NotificationDetails(
          android: _getAndroidInfoDetails(),
          linux: _getLinuxDetails('Info', 'info'),
        );
    }
  }

  AndroidNotificationDetails _getAndroidMessageDetails() {
    return const AndroidNotificationDetails(
      'messages',
      'Messages',
      channelDescription: 'Notifications for new messages',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@drawable/message_icon',
      largeIcon: DrawableResourceAndroidBitmap('@drawable/ytalk_large'),
      showWhen: true,
    );
  }

  AndroidNotificationDetails _getAndroidCallDetails() {
    return const AndroidNotificationDetails(
      'calls',
      'Calls',
      channelDescription: 'Notifications for incoming calls',
      importance: Importance.max,
      priority: Priority.max,
      icon: '@drawable/call_icon',
      largeIcon: DrawableResourceAndroidBitmap('@drawable/ytalk_large'),
      showWhen: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.call,
    );
  }

  AndroidNotificationDetails _getAndroidStatusDetails() {
    return const AndroidNotificationDetails(
      'status',
      'Status',
      channelDescription: 'User status notifications',
      importance: Importance.low,
      priority: Priority.low,
      icon: '@drawable/status_icon',
      showWhen: true,
    );
  }

  AndroidNotificationDetails _getAndroidErrorDetails() {
    return const AndroidNotificationDetails(
      'errors',
      'Errors',
      channelDescription: 'Error notifications',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@drawable/error_icon',
      showWhen: true,
    );
  }

  AndroidNotificationDetails _getAndroidInfoDetails() {
    return const AndroidNotificationDetails(
      'info',
      'Information',
      channelDescription: 'General information notifications',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: '@drawable/info_icon',
      showWhen: true,
    );
  }

  LinuxNotificationDetails _getLinuxDetails(String category, String sound) {
    return LinuxNotificationDetails(
      category: LinuxNotificationCategory.im,
      urgency: LinuxNotificationUrgency.normal,
    );
  }

  String _getMessageTypeDescription(ytalk_message.MessageType type) {
    switch (type) {
      case ytalk_message.MessageType.text:
        return '';
      case ytalk_message.MessageType.image:
        return '📷 Image';
      case ytalk_message.MessageType.file:
        return '📎 File';
      case ytalk_message.MessageType.system:
        return 'System message';
      case ytalk_message.MessageType.callInvite:
        return '📞 Call invitation';
      case ytalk_message.MessageType.callEnd:
        return '📞 Call ended';
    }
  }

  // Settings
  void setNotificationsEnabled(bool enabled) {
    _notificationsEnabled = enabled;
  }

  bool get notificationsEnabled => _notificationsEnabled;

  // Check if notifications are supported on current platform
  bool get isSupported {
    return Platform.isAndroid || Platform.isLinux || Platform.isWindows || Platform.isIOS;
  }

  void dispose() {
    // Cleanup if needed
  }
}

enum NotificationCategory {
  message,
  call,
  status,
  error,
  info,
}
