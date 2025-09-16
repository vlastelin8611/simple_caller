import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/models/message.dart';
import 'package:ytalk/services/webrtc_service.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/audio_service.dart';

class CallProvider extends ChangeNotifier {
  final WebRTCService _webrtcService = WebRTCService();
  final NetworkService _networkService = NetworkService();

  // Current call information
  User? _caller;
  User? _callee;
  String? _currentChatId;
  List<User> _participants = [];
  
  // Call state
  CallState _callState = CallState.none;
  CallType _callType = CallType.audio;
  Duration _callDuration = Duration.zero;
  Timer? _callTimer;
  
  // Media streams
  MediaStream? _localStream;
  Map<String, MediaStream> _remoteStreams = {};
  
  // Call controls
  bool _isMicMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = false;
  bool _isScreenSharing = false;
  
  // Error handling
  String? _errorMessage;
  
  // Subscriptions
  StreamSubscription? _callStateSubscription;
  StreamSubscription? _localStreamSubscription;
  StreamSubscription? _remoteStreamsSubscription;
  StreamSubscription? _errorSubscription;
  StreamSubscription? _callSignalSubscription;
  

  // Getters
  User? get caller => _caller;
  User? get callee => _callee;
  String? get currentChatId => _currentChatId;
  List<User> get participants => List.from(_participants);
  CallState get callState => _callState;
  CallType get callType => _callType;
  Duration get callDuration => _callDuration;
  MediaStream? get localStream => _localStream;
  Map<String, MediaStream> get remoteStreams => Map.from(_remoteStreams);
  bool get isMicMuted => _isMicMuted;
  bool get isCameraOff => _isCameraOff;
  bool get isSpeakerOn => _isSpeakerOn;
  bool get isScreenSharing => _isScreenSharing;
  String? get errorMessage => _errorMessage;
  
  bool get isInCall => _callState != CallState.none && _callState != CallState.ended;
  bool get isConnected => _callState == CallState.connected;
  bool get isRinging => _callState == CallState.ringing;

  CallProvider() {
    _initializeWebRTC();
  }

  void _initializeWebRTC() async {
    try {
      await _webrtcService.initialize();
      
      // Setup WebRTC callbacks
      _webrtcService.onOfferCreated = _handleOfferCreated;
      _webrtcService.onAnswerCreated = _handleAnswerCreated;
      _webrtcService.onIceCandidateGenerated = _handleIceCandidateGenerated;
      
      // Subscribe to WebRTC streams
      _callStateSubscription = _webrtcService.callStateStream.listen(_onCallStateChanged);
      _localStreamSubscription = _webrtcService.localStreamStream.listen(_onLocalStreamChanged);
      _remoteStreamsSubscription = _webrtcService.remoteStreamsStream.listen(_onRemoteStreamsChanged);
      _errorSubscription = _webrtcService.errorStream.listen(_onError);
      
      // Subscribe to WebRTC call signals from NetworkService
      _callSignalSubscription = _networkService.callSignalReceived.listen((signal) {
        _handleCallSignal(signal);
      });
      
      debugPrint('CallProvider initialized successfully');
    } catch (e) {
      _errorMessage = 'Failed to initialize call service: $e';
      debugPrint('CallProvider initialization error: $e');
      notifyListeners();
    }
  }
  
  void _handleCallSignal(Map<String, dynamic> signal) {
    debugPrint('✅ CallProvider received signal: ${signal['type']} from ${signal['from']}');
    debugPrint('📞 Full signal data: $signal');
    
    switch (signal['type']) {
      case 'call-offer':
        debugPrint('🔄 Processing call-offer...');
        _handleIncomingCallOffer(signal);
        break;
      case 'call-answer':
        debugPrint('🔄 Processing call-answer...');
        _handleCallAnswer(signal);
        break;
      case 'ice-candidate':
        debugPrint('🔄 Processing ice-candidate...');
        _handleIceCandidate(signal);
        break;
      case 'call-end':
        debugPrint('🔄 Processing call-end...');
        _handleCallEnd(signal);
        break;
      default:
        debugPrint('❓ Unknown signal type: ${signal['type']}');
    }
  }
  
  void _handleIncomingCallOffer(Map<String, dynamic> signal) {
    // Handle incoming call offer
    debugPrint('Handling incoming call offer from ${signal['from']}');
    if (signal['offer'] != null && signal['from'] != null) {
      final callType = signal['callType'] == 'video' ? CallType.video : CallType.audio;
      debugPrint('Call offer details - Type: ${signal['callType']}, Offer: ${signal['offer']}');
      
      // For testing - automatically accept calls
      // In production, this should show incoming call UI
      _webrtcService.acceptCall(
        callerId: signal['from'],
        offer: Map<String, dynamic>.from(signal['offer']),
        callType: callType,
      );
      
      _callState = CallState.connecting;
      notifyListeners();
    }
  }
  
  void _handleCallAnswer(Map<String, dynamic> signal) {
    // Handle call answer
    debugPrint('Handling call answer from ${signal['from']}');
    if (signal['answer'] != null && signal['from'] != null) {
      _webrtcService.handleAnswer(
        userId: signal['from'],
        answer: Map<String, dynamic>.from(signal['answer']),
      );
    }
  }
  
  void _handleIceCandidate(Map<String, dynamic> signal) {
    // Handle ICE candidate
    debugPrint('Handling ICE candidate from ${signal['from']}');
    if (signal['candidate'] != null && signal['from'] != null) {
      _webrtcService.handleIceCandidate(
        userId: signal['from'],
        candidate: Map<String, dynamic>.from(signal['candidate']),
      );
    }
  }
  
  void _handleCallEnd(Map<String, dynamic> signal) {
    // Handle call end
    debugPrint('Handling call end from ${signal['from']}');
    endCall();
  }

  // Start outgoing call
  Future<void> startCall({
    required User targetUser,
    required CallType callType,
    required String chatId,
    User? currentUser,
  }) async {
    try {
      debugPrint('Starting $callType call to ${targetUser.displayName}');
      
      _callee = targetUser;
      _caller = currentUser;
      _currentChatId = chatId;
      _callType = callType;
      _participants = [if (currentUser != null) currentUser, targetUser];
      _errorMessage = null;
      
      await _webrtcService.startCall(
        targetUserId: targetUser.id,
        callType: callType,
      );
      
      // Play outgoing call sound
      await AudioService().playNotificationSound(NotificationSound.outgoingCall);
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to start call: $e';
      debugPrint('Error starting call: $e');
      notifyListeners();
    }
  }

  // Accept incoming call
  Future<void> acceptCall({
    required User caller,
    required Map<String, dynamic> offer,
    required CallType callType,
    required String chatId,
    User? currentUser,
  }) async {
    try {
      debugPrint('Accepting $callType call from ${caller.displayName}');
      
      _caller = caller;
      _callee = currentUser;
      _currentChatId = chatId;
      _callType = callType;
      _participants = [caller, if (currentUser != null) currentUser];
      _errorMessage = null;
      
      await _webrtcService.acceptCall(
        callerId: caller.id,
        offer: offer,
        callType: callType,
      );
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to accept call: $e';
      debugPrint('Error accepting call: $e');
      notifyListeners();
    }
  }

  // Reject incoming call
  Future<void> rejectCall(String callerId) async {
    try {
      debugPrint('Rejecting call from $callerId');
      
      await _webrtcService.rejectCall(callerId);
      await _resetCallState();
      
    } catch (e) {
      _errorMessage = 'Failed to reject call: $e';
      debugPrint('Error rejecting call: $e');
      notifyListeners();
    }
  }

  // End current call
  Future<void> endCall() async {
    try {
      debugPrint('Ending call...');
      
      await _webrtcService.endCall();
      
      // Play call end sound
      await AudioService().playNotificationSound(NotificationSound.callEnd);
      
      await _resetCallState();
      
    } catch (e) {
      _errorMessage = 'Failed to end call: $e';
      debugPrint('Error ending call: $e');
      notifyListeners();
    }
  }

  // Handle incoming offer
  Future<void> handleIncomingOffer({
    required User caller,
    required Map<String, dynamic> offer,
    required CallType callType,
    required String chatId,
  }) async {
    try {
      debugPrint('Handling incoming offer from ${caller.displayName}');
      
      _caller = caller;
      _currentChatId = chatId;
      _callType = callType;
      _callState = CallState.ringing;
      _participants = [caller];
      
      // Play incoming call sound
      await AudioService().playNotificationSound(NotificationSound.incomingCall);
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to handle incoming offer: $e';
      debugPrint('Error handling incoming offer: $e');
      notifyListeners();
    }
  }

  // Handle answer from callee
  Future<void> handleAnswer(String userId, Map<String, dynamic> answer) async {
    await _webrtcService.handleAnswer(userId: userId, answer: answer);
  }

  // Handle ICE candidate
  Future<void> handleIceCandidate(String userId, Map<String, dynamic> candidate) async {
    await _webrtcService.handleIceCandidate(userId: userId, candidate: candidate);
  }

  // Toggle microphone
  Future<void> toggleMicrophone() async {
    await _webrtcService.toggleMicrophone();
    _isMicMuted = _webrtcService.isMicMuted;
    notifyListeners();
  }

  // Toggle camera
  Future<void> toggleCamera() async {
    await _webrtcService.toggleCamera();
    _isCameraOff = _webrtcService.isCameraOff;
    notifyListeners();
  }

  // Switch camera
  Future<void> switchCamera() async {
    await _webrtcService.switchCamera();
  }

  // Toggle speaker
  Future<void> toggleSpeaker() async {
    await _webrtcService.toggleSpeaker();
    _isSpeakerOn = _webrtcService.isSpeakerOn;
    notifyListeners();
  }

  // Start screen sharing
  Future<void> startScreenShare() async {
    try {
      await _webrtcService.startScreenShare();
      _isScreenSharing = _webrtcService.isScreenSharing;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to start screen sharing: $e';
      debugPrint('Error starting screen share: $e');
      notifyListeners();
    }
  }

  // Stop screen sharing
  Future<void> stopScreenShare() async {
    try {
      await _webrtcService.stopScreenShare();
      _isScreenSharing = _webrtcService.isScreenSharing;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to stop screen sharing: $e';
      debugPrint('Error stopping screen share: $e');
      notifyListeners();
    }
  }

  // Add participant to group call
  Future<void> addParticipant(User participant) async {
    try {
      if (!_participants.any((p) => p.id == participant.id)) {
        _participants.add(participant);
        
        // Start WebRTC connection with new participant
        await _webrtcService.startCall(
          targetUserId: participant.id,
          callType: _callType,
          isGroup: true,
        );
        
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = 'Failed to add participant: $e';
      debugPrint('Error adding participant: $e');
      notifyListeners();
    }
  }

  // Remove participant from group call
  Future<void> removeParticipant(String participantId) async {
    try {
      _participants.removeWhere((p) => p.id == participantId);
      _remoteStreams.remove(participantId);
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to remove participant: $e';
      debugPrint('Error removing participant: $e');
      notifyListeners();
    }
  }

  // WebRTC event handlers
  void _onCallStateChanged(CallState newState) {
    _callState = newState;
    
    switch (newState) {
      case CallState.connected:
        _startCallTimer();
        break;
      case CallState.ended:
        _stopCallTimer();
        _resetCallState();
        break;
      default:
        break;
    }
    
    notifyListeners();
  }

  void _onLocalStreamChanged(MediaStream? stream) {
    _localStream = stream;
    notifyListeners();
  }

  void _onRemoteStreamsChanged(Map<String, MediaStream> streams) {
    _remoteStreams = streams;
    notifyListeners();
  }

  void _onError(String error) {
    _errorMessage = error;
    notifyListeners();
  }

  // Signaling callbacks
  void _handleOfferCreated(String userId, Map<String, dynamic> offer) {
    debugPrint('Sending call offer to $userId via signaling');
    _networkService.sendCallOffer(
      chatId: _currentChatId ?? '',
      offer: offer,
      targetUserId: userId,
      callType: _callType == CallType.video ? 'video' : 'audio',
      callerId: _caller?.id ?? '',
    );
  }


  void _handleAnswerCreated(String userId, Map<String, dynamic> answer) {
    debugPrint('Sending call answer to $userId via signaling');
    _networkService.sendCallAnswer(
      chatId: _currentChatId ?? '',
      answer: answer,
      targetUserId: userId,
    );
  }

  void _handleIceCandidateGenerated(String userId, Map<String, dynamic> candidate) {
    debugPrint('Sending ICE candidate to $userId via signaling');
    _networkService.sendIceCandidate(_currentChatId ?? '', candidate, userId);
  }

  // Timer management
  void _startCallTimer() {
    _callDuration = Duration.zero;
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _callDuration = Duration(seconds: _callDuration.inSeconds + 1);
      notifyListeners();
    });
  }

  void _stopCallTimer() {
    _callTimer?.cancel();
    _callTimer = null;
  }

  // Reset call state
  Future<void> _resetCallState() async {
    _caller = null;
    _callee = null;
    _currentChatId = null;
    _participants.clear();
    _callState = CallState.none;
    _callType = CallType.audio;
    _localStream = null;
    _remoteStreams.clear();
    _isMicMuted = false;
    _isCameraOff = false;
    _isSpeakerOn = false;
    _isScreenSharing = false;
    _callDuration = Duration.zero;
    _stopCallTimer();
    
    notifyListeners();
  }

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Format call duration
  String get formattedCallDuration {
    final hours = _callDuration.inHours;
    final minutes = (_callDuration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (_callDuration.inSeconds % 60).toString().padLeft(2, '0');
    
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    } else {
      return '$minutes:$seconds';
    }
  }

  // Get participant by ID
  User? getParticipantById(String id) {
    try {
      return _participants.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  @override
  void dispose() {
    debugPrint('Disposing CallProvider...');
    
    _stopCallTimer();
    _callStateSubscription?.cancel();
    _localStreamSubscription?.cancel();
    _remoteStreamsSubscription?.cancel();
    _errorSubscription?.cancel();
    _callSignalSubscription?.cancel();
    _webrtcService.dispose();
    
    super.dispose();
  }
}
