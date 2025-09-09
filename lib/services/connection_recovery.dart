import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/webrtc_service.dart';

class ConnectionRecoveryService {
  static final ConnectionRecoveryService _instance = ConnectionRecoveryService._internal();
  factory ConnectionRecoveryService() => _instance;
  ConnectionRecoveryService._internal();

  Timer? _reconnectionTimer;
  int _reconnectionAttempts = 0;
  static const int _maxReconnectionAttempts = 5;
  static const Duration _reconnectionInterval = Duration(seconds: 3);

  bool _isRecovering = false;
  String? _lastChatId;

  final StreamController<String> _connectionStatusController = StreamController<String>.broadcast();
  Stream<String> get connectionStatusStream => _connectionStatusController.stream;

  // Start monitoring connections
  void startMonitoring(String chatId) {
    _lastChatId = chatId;
    _startWebSocketMonitoring();
    _startWebRTCMonitoring();
  }

  // Stop monitoring
  void stopMonitoring() {
    _reconnectionTimer?.cancel();
    _isRecovering = false;
    _reconnectionAttempts = 0;
    _lastChatId = null;
  }

  // Monitor WebSocket connection
  void _startWebSocketMonitoring() {
    Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_lastChatId == null) {
        timer.cancel();
        return;
      }

      final networkService = NetworkService();
      if (!networkService.isConnectedToChat) {
        debugPrint('WebSocket connection lost, attempting recovery...');
        _attemptWebSocketReconnection();
      }
    });
  }

  // Monitor WebRTC connections
  void _startWebRTCMonitoring() {
    final webrtcService = WebRTCService();
    
    // Monitor call state changes
    webrtcService.callStateStream.listen((state) {
      if (state == CallState.ended && _isRecovering) {
        debugPrint('WebRTC connection lost during call');
        _attemptWebRTCReconnection();
      }
    });
  }

  // Attempt WebSocket reconnection
  Future<void> _attemptWebSocketReconnection() async {
    if (_isRecovering || _reconnectionAttempts >= _maxReconnectionAttempts) {
      return;
    }

    _isRecovering = true;
    _reconnectionAttempts++;
    
    _connectionStatusController.add('Reconnecting... (${_reconnectionAttempts}/$_maxReconnectionAttempts)');
    
    try {
      debugPrint('WebSocket reconnection attempt $_reconnectionAttempts');
      
      final networkService = NetworkService();
      
      // Try to reconnect to the last chat
      if (_lastChatId != null) {
        // Note: In a real implementation, we'd need the host IP and port
        // For now, we'll just attempt to reinitialize the connection
        await networkService.initialize();
        
        await Future.delayed(_reconnectionInterval);
        
        // Check if connection is restored
        if (networkService.isConnectedToChat) {
          _onReconnectionSuccess('WebSocket connection restored');
        } else {
          _scheduleNextReconnectionAttempt();
        }
      }
    } catch (e) {
      debugPrint('WebSocket reconnection failed: $e');
      _scheduleNextReconnectionAttempt();
    }
  }

  // Attempt WebRTC reconnection
  Future<void> _attemptWebRTCReconnection() async {
    if (_isRecovering || _reconnectionAttempts >= _maxReconnectionAttempts) {
      return;
    }

    _isRecovering = true;
    _reconnectionAttempts++;
    
    _connectionStatusController.add('Reconnecting call... (${_reconnectionAttempts}/$_maxReconnectionAttempts)');
    
    try {
      debugPrint('WebRTC reconnection attempt $_reconnectionAttempts');
      
      final webrtcService = WebRTCService();
      
      // Try to reinitialize WebRTC service
      await webrtcService.initialize();
      
      await Future.delayed(_reconnectionInterval);
      
      // In a real implementation, we'd attempt to rejoin the call
      // For now, we'll just mark as attempt made
      _scheduleNextReconnectionAttempt();
      
    } catch (e) {
      debugPrint('WebRTC reconnection failed: $e');
      _scheduleNextReconnectionAttempt();
    }
  }

  // Schedule next reconnection attempt
  void _scheduleNextReconnectionAttempt() {
    if (_reconnectionAttempts >= _maxReconnectionAttempts) {
      _onReconnectionFailed();
      return;
    }

    _reconnectionTimer = Timer(_reconnectionInterval, () {
      _isRecovering = false;
      if (_lastChatId != null) {
        final networkService = NetworkService();
        if (!networkService.isConnectedToChat) {
          _attemptWebSocketReconnection();
        }
      }
    });
  }

  // Handle successful reconnection
  void _onReconnectionSuccess(String message) {
    debugPrint('Reconnection successful: $message');
    
    _isRecovering = false;
    _reconnectionAttempts = 0;
    _reconnectionTimer?.cancel();
    
    _connectionStatusController.add('Connection restored');
    
    // Clear status after 3 seconds
    Timer(const Duration(seconds: 3), () {
      _connectionStatusController.add('');
    });
  }

  // Handle failed reconnection
  void _onReconnectionFailed() {
    debugPrint('Reconnection failed after $_maxReconnectionAttempts attempts');
    
    _isRecovering = false;
    _reconnectionAttempts = 0;
    _reconnectionTimer?.cancel();
    
    _connectionStatusController.add('Connection lost. Please try again manually.');
    
    // Clear status after 5 seconds
    Timer(const Duration(seconds: 5), () {
      _connectionStatusController.add('');
    });
  }

  // Manually trigger reconnection
  Future<void> manualReconnect(String chatId) async {
    _lastChatId = chatId;
    _reconnectionAttempts = 0;
    _isRecovering = false;
    
    await _attemptWebSocketReconnection();
  }

  // Check network connectivity
  Future<bool> checkNetworkConnectivity() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (e) {
      debugPrint('Network connectivity check failed: $e');
      return false;
    }
  }

  // Get connection quality metrics
  Map<String, dynamic> getConnectionMetrics() {
    return {
      'isRecovering': _isRecovering,
      'reconnectionAttempts': _reconnectionAttempts,
      'maxAttempts': _maxReconnectionAttempts,
      'lastChatId': _lastChatId,
      'isWebSocketConnected': NetworkService().isConnectedToChat,
      'isWebRTCActive': WebRTCService().callState != CallState.none,
    };
  }

  // Dispose resources
  void dispose() {
    _reconnectionTimer?.cancel();
    _connectionStatusController.close();
    stopMonitoring();
  }
}
