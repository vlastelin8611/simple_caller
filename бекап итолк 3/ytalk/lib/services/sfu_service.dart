import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// SFU (Selective Forwarding Unit) Service for large group calls
/// 
/// This service is designed to handle group calls with more than 8 participants
/// by using a centralized SFU server instead of mesh connections.
/// 
/// For deployment: Use Jitsi Videobridge, Kurento, or similar SFU solutions
class SFUService {
  static final SFUService _instance = SFUService._internal();
  factory SFUService() => _instance;
  SFUService._internal();

  static const int _meshLimit = 8; // TS requires min 5 participants for mesh, we support up to 8
  static const Map<String, dynamic> _rtcConfiguration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      // TODO: Add TURN server configuration for production
      // {'urls': 'turn:your-turn-server.com:3478', 'username': 'user', 'credential': 'pass'},
    ],
  };

  // SFU connection state
  RTCPeerConnection? _sfuConnection;
  MediaStream? _localStream;
  final Map<String, MediaStream> _remoteStreams = {};
  WebSocket? _sfuWebSocket;
  
  // SFU server configuration
  String? _sfuServerUrl;
  String? _roomId;
  String? _participantId;
  bool _isConnected = false;

  // Stream controllers
  final StreamController<Map<String, MediaStream>> _remoteStreamsController = 
      StreamController<Map<String, MediaStream>>.broadcast();
  final StreamController<String> _connectionStateController = 
      StreamController<String>.broadcast();

  // Public streams
  Stream<Map<String, MediaStream>> get remoteStreamsStream => _remoteStreamsController.stream;
  Stream<String> get connectionStateStream => _connectionStateController.stream;

  // Getters
  bool get isConnected => _isConnected;
  bool get canUseMesh => false; // This service is for SFU only
  Map<String, MediaStream> get remoteStreams => Map.from(_remoteStreams);

  /// Initialize SFU service with server configuration
  Future<void> initialize({
    String? sfuServerUrl,
  }) async {
    _sfuServerUrl = sfuServerUrl ?? _getDefaultSFUServer();
    debugPrint('SFU Service initialized with server: $_sfuServerUrl');
  }

  /// Check if SFU should be used based on participant count
  static bool shouldUseSFU(int participantCount) {
    return participantCount > _meshLimit;
  }

  /// Join SFU room for group call
  Future<bool> joinRoom({
    required String roomId,
    required String participantId,
    required MediaStream localStream,
  }) async {
    try {
      _roomId = roomId;
      _participantId = participantId;
      _localStream = localStream;

      debugPrint('Joining SFU room: $roomId as $participantId');

      // Connect to SFU WebSocket
      await _connectToSFU();

      // Create peer connection to SFU
      await _createSFUPeerConnection();

      // Add local stream
      if (_localStream != null) {
        _localStream!.getTracks().forEach((track) {
          _sfuConnection!.addTrack(track, _localStream!);
        });
      }

      // Send join signal
      await _sendSFUMessage({
        'type': 'join',
        'roomId': roomId,
        'participantId': participantId,
      });

      _connectionStateController.add('connecting');
      return true;

    } catch (e) {
      debugPrint('Error joining SFU room: $e');
      _connectionStateController.add('error: $e');
      return false;
    }
  }

  /// Leave SFU room
  Future<void> leaveRoom() async {
    try {
      debugPrint('Leaving SFU room: $_roomId');

      // Send leave signal
      if (_isConnected) {
        await _sendSFUMessage({
          'type': 'leave',
          'roomId': _roomId,
          'participantId': _participantId,
        });
      }

      // Cleanup connections
      await _cleanup();

    } catch (e) {
      debugPrint('Error leaving SFU room: $e');
    }
  }

  /// Connect to SFU WebSocket server
  Future<void> _connectToSFU() async {
    try {
      final wsUrl = '$_sfuServerUrl/ws';
      _sfuWebSocket = await WebSocket.connect(wsUrl);

      _sfuWebSocket!.listen(
        (data) => _handleSFUMessage(json.decode(data)),
        onDone: () {
          debugPrint('SFU WebSocket closed');
          _isConnected = false;
          _connectionStateController.add('disconnected');
        },
        onError: (error) {
          debugPrint('SFU WebSocket error: $error');
          _connectionStateController.add('error: $error');
        },
      );

      debugPrint('Connected to SFU WebSocket');
    } catch (e) {
      debugPrint('Failed to connect to SFU WebSocket: $e');
      throw Exception('SFU connection failed: $e');
    }
  }

  /// Create peer connection to SFU server
  Future<void> _createSFUPeerConnection() async {
    _sfuConnection = await createPeerConnection(_rtcConfiguration);

    // Handle ICE candidates
    _sfuConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      _sendSFUMessage({
        'type': 'ice-candidate',
        'candidate': candidate.toMap(),
        'participantId': _participantId,
      });
    };

    // Handle remote streams
    _sfuConnection!.onTrack = (RTCTrackEvent event) {
      debugPrint('Received remote track from SFU');
      
      // SFU typically sends streams with participant IDs in stream labels
      final streamId = event.streams.first.id;
      _remoteStreams[streamId] = event.streams.first;
      _remoteStreamsController.add(Map.from(_remoteStreams));
    };

    // Handle connection state
    _sfuConnection!.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('SFU peer connection state: $state');
      
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          _isConnected = true;
          _connectionStateController.add('connected');
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
          _isConnected = false;
          _connectionStateController.add('disconnected');
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          _isConnected = false;
          _connectionStateController.add('closed');
          break;
        default:
          _connectionStateController.add(state.toString());
      }
    };
  }

  /// Handle SFU signaling messages
  void _handleSFUMessage(Map<String, dynamic> message) {
    switch (message['type']) {
      case 'joined':
        debugPrint('Successfully joined SFU room');
        break;

      case 'participant-joined':
        debugPrint('New participant joined: ${message['participantId']}');
        break;

      case 'participant-left':
        debugPrint('Participant left: ${message['participantId']}');
        final participantId = message['participantId'];
        _remoteStreams.remove(participantId);
        _remoteStreamsController.add(Map.from(_remoteStreams));
        break;

      case 'offer':
        _handleOffer(message['offer']);
        break;

      case 'answer':
        _handleAnswer(message['answer']);
        break;

      case 'ice-candidate':
        _handleIceCandidate(message['candidate']);
        break;

      case 'error':
        debugPrint('SFU error: ${message['message']}');
        _connectionStateController.add('error: ${message['message']}');
        break;
    }
  }

  /// Handle SDP offer from SFU
  void _handleOffer(Map<String, dynamic> offer) async {
    try {
      await _sfuConnection!.setRemoteDescription(
        RTCSessionDescription(offer['sdp'], offer['type'])
      );

      final answer = await _sfuConnection!.createAnswer();
      await _sfuConnection!.setLocalDescription(answer);

      await _sendSFUMessage({
        'type': 'answer',
        'answer': answer.toMap(),
        'participantId': _participantId,
      });
    } catch (e) {
      debugPrint('Error handling SFU offer: $e');
    }
  }

  /// Handle SDP answer from SFU
  void _handleAnswer(Map<String, dynamic> answer) async {
    try {
      await _sfuConnection!.setRemoteDescription(
        RTCSessionDescription(answer['sdp'], answer['type'])
      );
    } catch (e) {
      debugPrint('Error handling SFU answer: $e');
    }
  }

  /// Handle ICE candidate from SFU
  void _handleIceCandidate(Map<String, dynamic> candidate) async {
    try {
      await _sfuConnection!.addCandidate(
        RTCIceCandidate(
          candidate['candidate'],
          candidate['sdpMid'],
          candidate['sdpMLineIndex'],
        )
      );
    } catch (e) {
      debugPrint('Error handling ICE candidate: $e');
    }
  }

  /// Send message to SFU server
  Future<void> _sendSFUMessage(Map<String, dynamic> message) async {
    if (_sfuWebSocket != null) {
      _sfuWebSocket!.add(json.encode(message));
    }
  }

  /// Update local stream (for screen sharing, etc.)
  Future<void> updateLocalStream(MediaStream newStream) async {
    if (_sfuConnection != null && _isConnected) {
      // Replace tracks in existing connection
      final senders = _sfuConnection!.getSenders();
      final newTracks = newStream.getTracks();

      for (int i = 0; i < senders.length && i < newTracks.length; i++) {
        await senders[i].replaceTrack(newTracks[i]);
      }

      _localStream = newStream;
    }
  }

  /// Get SFU server statistics
  Map<String, dynamic> getStatistics() {
    return {
      'isConnected': _isConnected,
      'sfuServerUrl': _sfuServerUrl,
      'roomId': _roomId,
      'participantId': _participantId,
      'remoteStreamsCount': _remoteStreams.length,
      'localStreamActive': _localStream != null,
    };
  }

  /// Get default SFU server URL
  String _getDefaultSFUServer() {
    // In production, this should be configurable
    // For development/testing, use local or demo SFU server
    return 'ws://localhost:8080'; // Default local Jitsi Videobridge or similar
  }

  /// Cleanup SFU resources
  Future<void> _cleanup() async {
    _isConnected = false;
    
    await _sfuConnection?.close();
    await _sfuWebSocket?.close();
    
    _sfuConnection = null;
    _sfuWebSocket = null;
    _localStream = null;
    _remoteStreams.clear();
    
    _roomId = null;
    _participantId = null;

    _remoteStreamsController.add({});
    _connectionStateController.add('cleaned');
  }

  /// Dispose SFU service
  Future<void> dispose() async {
    await _cleanup();
    await _remoteStreamsController.close();
    await _connectionStateController.close();
  }

  /// SFU deployment information
  static String getDeploymentInfo() {
    return '''
SFU Server Deployment Options:

1. Jitsi Videobridge (Open Source)
   - Docker: jitsi/jvb:stable
   - Config: Configure XMPP and WebRTC settings
   - Scaling: Supports 100+ participants per bridge

2. Kurento Media Server
   - Docker: kurento/kurento-media-server
   - Config: WebRTC and media processing
   - Scaling: High performance media routing

3. Mediasoup (Node.js)
   - NPM: npm install mediasoup
   - Config: Worker-based architecture  
   - Scaling: Horizontal scaling support

4. Ion SFU (Go)
   - GitHub: github.com/pion/ion-sfu
   - Config: Simple WebRTC SFU
   - Scaling: Cloud-native design

For production deployment:
- Use load balancers for multiple SFU instances
- Configure TURN servers for NAT traversal
- Monitor bandwidth and CPU usage
- Implement participant limits per room
    ''';
  }
}
