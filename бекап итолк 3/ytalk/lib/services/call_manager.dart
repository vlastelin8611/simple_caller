import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ytalk/providers/call_provider.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/webrtc_service.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/screens/incoming_call_screen.dart';

class CallManager {
  static final CallManager _instance = CallManager._internal();
  factory CallManager() => _instance;
  CallManager._internal();

  StreamSubscription? _callSignalSubscription;
  bool _isInitialized = false;

  Future<void> initialize(BuildContext context) async {
    if (_isInitialized) return;
    
    try {
      final networkService = NetworkService();
      
      // Listen for incoming call signals
      _callSignalSubscription = networkService.callSignalReceived.listen((signal) {
        _handleCallSignal(context, signal);
      });
      
      _isInitialized = true;
      debugPrint('CallManager initialized');
    } catch (e) {
      debugPrint('Failed to initialize CallManager: $e');
    }
  }

  void _handleCallSignal(BuildContext context, Map<String, dynamic> signal) {
    debugPrint('Received call signal: ${signal['type']}');
    
    if (!context.mounted) return;
    
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    switch (signal['type']) {
      case 'call-offer':
        _handleIncomingCall(context, signal, callProvider, userProvider);
        break;
        
      case 'call-answer':
        _handleCallAnswer(signal, callProvider);
        break;
        
      case 'ice-candidate':
        _handleIceCandidate(signal, callProvider);
        break;
        
      case 'call-end':
        _handleCallEnd(signal, callProvider);
        break;
        
      // Legacy support
      case 'offer':
        _handleIncomingCall(context, signal, callProvider, userProvider);
        break;
        
      case 'answer':
        _handleCallAnswer(signal, callProvider);
        break;
    }
  }

  void _handleIncomingCall(
    BuildContext context,
    Map<String, dynamic> signal,
    CallProvider callProvider,
    UserProvider userProvider,
  ) {
    try {
      final callerId = signal['callerId'] ?? signal['userId'];
      final callType = signal['callType'] ?? 'audio';
      final chatId = signal['chatId'];
      final offerData = signal['data'];

      if (callerId == null || chatId == null || offerData == null) {
        debugPrint('Invalid call offer signal: missing required fields');
        return;
      }

      // Don't handle calls if already in call
      if (callProvider.isInCall) {
        debugPrint('Ignoring incoming call - already in call');
        return;
      }

      // Find caller info
      final caller = userProvider.getContactById(callerId);
      if (caller == null) {
        debugPrint('Caller not found in contacts: $callerId');
        return;
      }

      // Show incoming call screen
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => IncomingCallScreen(
            caller: caller,
            offer: offerData,
            callType: callType == 'video' ? CallType.video : CallType.audio,
            chatId: chatId,
          ),
          fullscreenDialog: true,
        ),
      );

    } catch (e) {
      debugPrint('Error handling incoming call: $e');
    }
  }

  void _handleCallAnswer(
    Map<String, dynamic> signal,
    CallProvider callProvider,
  ) {
    try {
      final userId = signal['targetUserId'] ?? signal['userId'];
      final answerData = signal['data'];

      if (userId == null || answerData == null) {
        debugPrint('Invalid call answer signal');
        return;
      }

      callProvider.handleAnswer(userId, answerData);
    } catch (e) {
      debugPrint('Error handling call answer: $e');
    }
  }

  void _handleIceCandidate(
    Map<String, dynamic> signal,
    CallProvider callProvider,
  ) {
    try {
      final userId = signal['targetUserId'] ?? signal['userId'];
      final candidateData = signal['data'];

      if (userId == null || candidateData == null) {
        debugPrint('Invalid ICE candidate signal');
        return;
      }

      callProvider.handleIceCandidate(userId, candidateData);
    } catch (e) {
      debugPrint('Error handling ICE candidate: $e');
    }
  }

  void _handleCallEnd(
    Map<String, dynamic> signal,
    CallProvider callProvider,
  ) {
    try {
      final reason = signal['reason'];
      debugPrint('Call ended${reason != null ? ' - $reason' : ''}');
      
      callProvider.endCall();
    } catch (e) {
      debugPrint('Error handling call end: $e');
    }
  }

  void dispose() {
    _callSignalSubscription?.cancel();
    _isInitialized = false;
    debugPrint('CallManager disposed');
  }
}
