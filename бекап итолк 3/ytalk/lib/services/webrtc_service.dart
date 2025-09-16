import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:ytalk/models/user.dart';

enum CallState {
  none,
  connecting,
  ringing,
  connected,
  reconnecting,
  ended,
}

enum CallType {
  audio,
  video,
}

class WebRTCService {
  static final WebRTCService _instance = WebRTCService._internal();
  factory WebRTCService() => _instance;
  WebRTCService._internal();

  // WebRTC Configuration
  static const Map<String, dynamic> _rtcConfiguration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
      {'urls': 'stun:stun3.l.google.com:19302'},
      {'urls': 'stun:stun4.l.google.com:19302'},
    ],
  };

  static const Map<String, dynamic> _rtcConstraints = {
    'mandatory': {},
    'optional': [
      {'DtlsSrtpKeyAgreement': true},
    ],
  };

  // Local streams
  MediaStream? _localStream;
  MediaStream? _localScreenStream;
  
  // Peer connections - for multiple participants
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, MediaStream> _remoteStreams = {};

  // Stream controllers for events
  final StreamController<CallState> _callStateController = StreamController<CallState>.broadcast();
  final StreamController<Map<String, MediaStream>> _remoteStreamsController = StreamController<Map<String, MediaStream>>.broadcast();
  final StreamController<MediaStream?> _localStreamController = StreamController<MediaStream?>.broadcast();
  final StreamController<String> _errorController = StreamController<String>.broadcast();

  // Streams for UI
  Stream<CallState> get callStateStream => _callStateController.stream;
  Stream<Map<String, MediaStream>> get remoteStreamsStream => _remoteStreamsController.stream;
  Stream<MediaStream?> get localStreamStream => _localStreamController.stream;
  Stream<String> get errorStream => _errorController.stream;

  // Current call state
  CallState _callState = CallState.none;
  CallType _callType = CallType.audio;
  bool _isMicMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = false;
  bool _isScreenSharing = false;

  // Getters
  CallState get callState => _callState;
  CallType get callType => _callType;
  bool get isMicMuted => _isMicMuted;
  bool get isCameraOff => _isCameraOff;
  bool get isSpeakerOn => _isSpeakerOn;
  bool get isScreenSharing => _isScreenSharing;
  MediaStream? get localStream => _localStream;
  Map<String, MediaStream> get remoteStreams => Map.from(_remoteStreams);

  // Callbacks for signaling
  Function(String userId, Map<String, dynamic> offer)? onOfferCreated;
  Function(String userId, Map<String, dynamic> answer)? onAnswerCreated;  
  Function(String userId, Map<String, dynamic> candidate)? onIceCandidateGenerated;

  // Initialize WebRTC
  Future<void> initialize() async {
    debugPrint('WebRTC Service initializing...');
    try {
      // Request permissions for camera and microphone
      await _requestPermissions();
      debugPrint('WebRTC Service initialized successfully');
    } catch (e) {
      debugPrint('Failed to initialize WebRTC Service: $e');
      _errorController.add('Failed to initialize WebRTC: $e');
    }
  }

  Future<void> _requestPermissions() async {
    if (kIsWeb) {
      // Web permissions are handled automatically
      return;
    }
    
    // For mobile platforms, permissions should be handled by the framework
    debugPrint('Requesting media permissions...');
  }

  // Start outgoing call
  Future<void> startCall({
    required String targetUserId,
    required CallType callType,
    bool isGroup = false,
  }) async {
    try {
      debugPrint('Starting $callType call to $targetUserId');
      
      _callType = callType;
      _setCallState(CallState.connecting);

      // Get local media
      await _getLocalMedia(callType);
      
      // Create peer connection
      final peerConnection = await _createPeerConnection(targetUserId);
      
      // Add local stream to peer connection
      if (_localStream != null) {
        _localStream!.getTracks().forEach((track) {
          peerConnection.addTrack(track, _localStream!);
        });
      }

      // Create and send offer
      final offer = await peerConnection.createOffer();
      await peerConnection.setLocalDescription(offer);
      
      if (onOfferCreated != null) {
        onOfferCreated!(targetUserId, offer.toMap());
      }

      debugPrint('Call offer sent to $targetUserId');
    } catch (e) {
      debugPrint('Error starting call: $e');
      _errorController.add('Failed to start call: $e');
      await endCall();
    }
  }

  // Accept incoming call
  Future<void> acceptCall({
    required String callerId,
    required Map<String, dynamic> offer,
    required CallType callType,
  }) async {
    try {
      debugPrint('Accepting $callType call from $callerId');
      
      _callType = callType;
      _setCallState(CallState.connecting);

      // Get local media
      await _getLocalMedia(callType);
      
      // Create peer connection
      final peerConnection = await _createPeerConnection(callerId);
      
      // Add local stream to peer connection
      if (_localStream != null) {
        _localStream!.getTracks().forEach((track) {
          peerConnection.addTrack(track, _localStream!);
        });
      }

      // Set remote description (offer)
      await peerConnection.setRemoteDescription(
        RTCSessionDescription(offer['sdp'], offer['type']),
      );

      // Create and send answer
      final answer = await peerConnection.createAnswer();
      await peerConnection.setLocalDescription(answer);
      
      if (onAnswerCreated != null) {
        onAnswerCreated!(callerId, answer.toMap());
      }

      _setCallState(CallState.connected);
      debugPrint('Call accepted and answer sent to $callerId');
    } catch (e) {
      debugPrint('Error accepting call: $e');
      _errorController.add('Failed to accept call: $e');
      await endCall();
    }
  }

  // Reject incoming call
  Future<void> rejectCall(String callerId) async {
    debugPrint('Rejecting call from $callerId');
    await _cleanupPeerConnection(callerId);
    _setCallState(CallState.ended);
  }

  // Handle answer from callee
  Future<void> handleAnswer({
    required String userId,
    required Map<String, dynamic> answer,
  }) async {
    try {
      debugPrint('Handling answer from $userId');
      
      final peerConnection = _peerConnections[userId];
      if (peerConnection != null) {
        await peerConnection.setRemoteDescription(
          RTCSessionDescription(answer['sdp'], answer['type']),
        );
        _setCallState(CallState.connected);
        debugPrint('Answer processed, call connected');
      }
    } catch (e) {
      debugPrint('Error handling answer: $e');
      _errorController.add('Failed to handle answer: $e');
    }
  }

  // Handle ICE candidate
  Future<void> handleIceCandidate({
    required String userId,
    required Map<String, dynamic> candidate,
  }) async {
    try {
      final peerConnection = _peerConnections[userId];
      if (peerConnection != null) {
        await peerConnection.addCandidate(
          RTCIceCandidate(
            candidate['candidate'],
            candidate['sdpMid'],
            candidate['sdpMLineIndex'],
          ),
        );
        debugPrint('ICE candidate added for $userId');
      }
    } catch (e) {
      debugPrint('Error handling ICE candidate: $e');
    }
  }

  // End call
  Future<void> endCall() async {
    try {
      debugPrint('Ending call...');
      
      // Stop local streams
      await _stopLocalStreams();
      
      // Close all peer connections
      for (final userId in _peerConnections.keys.toList()) {
        await _cleanupPeerConnection(userId);
      }
      
      _setCallState(CallState.ended);
      
      // Reset state
      _isMicMuted = false;
      _isCameraOff = false;
      _isSpeakerOn = false;
      _isScreenSharing = false;
      
      debugPrint('Call ended successfully');
    } catch (e) {
      debugPrint('Error ending call: $e');
      _errorController.add('Failed to end call: $e');
    }
  }

  // Toggle microphone
  Future<void> toggleMicrophone() async {
    if (_localStream != null) {
      _isMicMuted = !_isMicMuted;
      _localStream!.getAudioTracks().forEach((track) {
        track.enabled = !_isMicMuted;
      });
      debugPrint('Microphone ${_isMicMuted ? 'muted' : 'unmuted'}');
    }
  }

  // Toggle camera
  Future<void> toggleCamera() async {
    if (_localStream != null && _callType == CallType.video) {
      _isCameraOff = !_isCameraOff;
      _localStream!.getVideoTracks().forEach((track) {
        track.enabled = !_isCameraOff;
      });
      debugPrint('Camera ${_isCameraOff ? 'turned off' : 'turned on'}');
    }
  }

  // Switch camera (front/back)
  Future<void> switchCamera() async {
    if (_localStream != null && _callType == CallType.video) {
      final videoTrack = _localStream!.getVideoTracks().firstOrNull;
      if (videoTrack != null) {
        await Helper.switchCamera(videoTrack);
        debugPrint('Camera switched');
      }
    }
  }

  // Toggle speaker
  Future<void> toggleSpeaker() async {
    _isSpeakerOn = !_isSpeakerOn;
    await Helper.setSpeakerphoneOn(_isSpeakerOn);
    debugPrint('Speaker ${_isSpeakerOn ? 'enabled' : 'disabled'}');
  }

  // Start screen sharing
  Future<void> startScreenShare() async {
    try {
      if (_isScreenSharing) return;
      
      debugPrint('Starting screen share...');
      _localScreenStream = await navigator.mediaDevices.getDisplayMedia({
        'video': true,
        'audio': true,
      });

      // Replace video track in all peer connections
      for (final peerConnection in _peerConnections.values) {
        final videoTrack = _localScreenStream!.getVideoTracks().firstOrNull;
        if (videoTrack != null) {
          final senders = await peerConnection.getSenders();
          final sender = senders.firstWhere(
            (sender) => sender.track?.kind == 'video',
            orElse: () => throw Exception('No video sender found'),
          );
          await sender.replaceTrack(videoTrack);
        }
      }

      _isScreenSharing = true;
      _localStreamController.add(_localScreenStream);
      debugPrint('Screen sharing started');
      
    } catch (e) {
      debugPrint('Error starting screen share: $e');
      _errorController.add('Failed to start screen sharing: $e');
    }
  }

  // Stop screen sharing
  Future<void> stopScreenShare() async {
    try {
      if (!_isScreenSharing) return;
      
      debugPrint('Stopping screen share...');
      
      // Stop screen stream
      if (_localScreenStream != null) {
        _localScreenStream!.getTracks().forEach((track) => track.stop());
        _localScreenStream = null;
      }

      // Replace back with camera track
      if (_localStream != null) {
        for (final peerConnection in _peerConnections.values) {
          final videoTrack = _localStream!.getVideoTracks().firstOrNull;
          if (videoTrack != null) {
            final senders = await peerConnection.getSenders();
            final sender = senders.firstWhere(
              (sender) => sender.track?.kind == 'video',
              orElse: () => throw Exception('No video sender found'),
            );
            await sender.replaceTrack(videoTrack);
          }
        }
      }

      _isScreenSharing = false;
      _localStreamController.add(_localStream);
      debugPrint('Screen sharing stopped');
      
    } catch (e) {
      debugPrint('Error stopping screen share: $e');
      _errorController.add('Failed to stop screen sharing: $e');
    }
  }

  // Private methods

  Future<void> _getLocalMedia(CallType callType) async {
    try {
      debugPrint('Getting local media for $callType call...');
      
      final mediaConstraints = <String, dynamic>{
        'audio': true,
        'video': callType == CallType.video ? {
          'width': 640,
          'height': 480,
          'frameRate': 30,
        } : false,
      };

      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
      _localStreamController.add(_localStream);
      debugPrint('Local media acquired successfully');
      
    } catch (e) {
      debugPrint('Error getting local media: $e');
      throw Exception('Failed to access camera/microphone: $e');
    }
  }

  Future<RTCPeerConnection> _createPeerConnection(String userId) async {
    debugPrint('Creating peer connection for $userId');
    
    final peerConnection = await createPeerConnection(_rtcConfiguration, _rtcConstraints);
    _peerConnections[userId] = peerConnection;

    // Handle ICE candidates
    peerConnection.onIceCandidate = (RTCIceCandidate candidate) {
      debugPrint('ICE candidate generated for $userId');
      if (onIceCandidateGenerated != null) {
        onIceCandidateGenerated!(userId, candidate.toMap());
      }
    };

    // Handle remote stream
    peerConnection.onTrack = (RTCTrackEvent event) {
      debugPrint('Remote track received from $userId');
      if (event.streams.isNotEmpty) {
        _remoteStreams[userId] = event.streams.first;
        _remoteStreamsController.add(Map.from(_remoteStreams));
      }
    };

    // Handle connection state changes
    peerConnection.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('Peer connection state for $userId: $state');
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          if (_callState != CallState.connected) {
            _setCallState(CallState.connected);
          }
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          _cleanupPeerConnection(userId);
          if (_peerConnections.isEmpty) {
            _setCallState(CallState.ended);
          }
          break;
        default:
          break;
      }
    };

    return peerConnection;
  }

  Future<void> _cleanupPeerConnection(String userId) async {
    debugPrint('Cleaning up peer connection for $userId');
    
    final peerConnection = _peerConnections[userId];
    if (peerConnection != null) {
      await peerConnection.close();
      _peerConnections.remove(userId);
    }
    
    _remoteStreams.remove(userId);
    _remoteStreamsController.add(Map.from(_remoteStreams));
  }

  Future<void> _stopLocalStreams() async {
    debugPrint('Stopping local streams...');
    
    if (_localStream != null) {
      _localStream!.getTracks().forEach((track) => track.stop());
      _localStream = null;
    }
    
    if (_localScreenStream != null) {
      _localScreenStream!.getTracks().forEach((track) => track.stop());
      _localScreenStream = null;
    }
    
    _localStreamController.add(null);
  }

  void _setCallState(CallState newState) {
    if (_callState != newState) {
      _callState = newState;
      _callStateController.add(_callState);
      debugPrint('Call state changed to: $newState');
    }
  }

  // Dispose method
  Future<void> dispose() async {
    debugPrint('Disposing WebRTC Service...');
    
    await endCall();
    await _callStateController.close();
    await _remoteStreamsController.close();
    await _localStreamController.close();
    await _errorController.close();
    
    debugPrint('WebRTC Service disposed');
  }
}
