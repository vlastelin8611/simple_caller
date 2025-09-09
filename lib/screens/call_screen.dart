import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:ytalk/providers/call_provider.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/services/webrtc_service.dart';
import 'package:ytalk/widgets/user_avatar.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  
  bool _isControlsVisible = true;
  
  @override
  void initState() {
    super.initState();
    _initializeRenderers();
    _setupCallListeners();
  }

  @override
  void dispose() {
    _disposeRenderers();
    super.dispose();
  }

  void _initializeRenderers() async {
    await _localRenderer.initialize();
  }

  void _disposeRenderers() async {
    await _localRenderer.dispose();
    for (final renderer in _remoteRenderers.values) {
      await renderer.dispose();
    }
  }

  void _setupCallListeners() {
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    
    // Update local stream
    if (callProvider.localStream != null) {
      _localRenderer.srcObject = callProvider.localStream;
      setState(() {}); // Force rebuild to show video
    }
    
    // Update remote streams
    _updateRemoteStreams(callProvider.remoteStreams);
  }

  void _updateRemoteStreams(Map<String, MediaStream> streams) async {
    // Dispose removed streams
    final removedIds = _remoteRenderers.keys.where((id) => !streams.containsKey(id));
    for (final id in removedIds) {
      await _remoteRenderers[id]?.dispose();
      _remoteRenderers.remove(id);
    }
    
    // Add new streams
    for (final entry in streams.entries) {
      if (!_remoteRenderers.containsKey(entry.key)) {
        final renderer = RTCVideoRenderer();
        await renderer.initialize();
        renderer.srcObject = entry.value;
        _remoteRenderers[entry.key] = renderer;
      }
    }
    
    if (mounted) setState(() {});
  }

  void _toggleControls() {
    setState(() {
      _isControlsVisible = !_isControlsVisible;
    });
    
    // Hide controls after 3 seconds
    if (_isControlsVisible) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _isControlsVisible = false;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Consumer2<CallProvider, UserProvider>(
        builder: (context, callProvider, userProvider, child) {
          // Force update streams
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (callProvider.localStream != null && 
                _localRenderer.srcObject != callProvider.localStream) {
              _localRenderer.srcObject = callProvider.localStream;
              if (mounted) setState(() {});
            }
            _updateRemoteStreams(callProvider.remoteStreams);
          });
          
          return GestureDetector(
            onTap: _toggleControls,
            child: Stack(
              children: [
                // Remote video streams
                if (_remoteRenderers.isNotEmpty)
                  ...callProvider.remoteStreams.entries.map((entry) {
                    final renderer = _remoteRenderers[entry.key];
                    if (renderer == null) return const SizedBox();
                    
                    return Positioned.fill(
                      child: RTCVideoView(
                        renderer,
                        objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                      ),
                    );
                  }).toList()
                else
                  // Show user avatar when no video
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                      if (callProvider.callee != null)
                        UserAvatar(
                          name: callProvider.callee!.displayName,
                          size: 160,
                        )
                      else if (callProvider.caller != null)
                        UserAvatar(
                          name: callProvider.caller!.displayName,
                          size: 160,
                        ),
                        const SizedBox(height: 24),
                      if (callProvider.callee != null)
                        Text(
                          callProvider.callee!.displayName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        )
                      else if (callProvider.caller != null)
                        Text(
                          callProvider.caller!.displayName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _getCallStatusText(callProvider.callState),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                
                // Local video (pip)
                if (callProvider.callType == CallType.video && callProvider.localStream != null)
                  Positioned(
                    top: 60,
                    right: 16,
                    child: Container(
                      width: 120,
                      height: 160,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: RTCVideoView(
                          _localRenderer,
                          mirror: true,
                          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        ),
                      ),
                    ),
                  ),
                
                // Controls overlay
                if (_isControlsVisible)
                  Positioned(
                    bottom: 60,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Mute button
                        _buildControlButton(
                          icon: callProvider.isMicMuted ? Icons.mic_off : Icons.mic,
                          color: callProvider.isMicMuted ? Colors.red : Colors.white,
                          onPressed: callProvider.toggleMicrophone,
                        ),
                        
                        // Video button (if video call)
                        if (callProvider.callType == CallType.video)
                          _buildControlButton(
                            icon: callProvider.isCameraOff ? Icons.videocam_off : Icons.videocam,
                            color: callProvider.isCameraOff ? Colors.red : Colors.white,
                            onPressed: callProvider.toggleCamera,
                          ),
                        
                        // Speaker button
                        _buildControlButton(
                          icon: callProvider.isSpeakerOn ? Icons.volume_up : Icons.volume_down,
                          color: Colors.white,
                          onPressed: callProvider.toggleSpeaker,
                        ),
                        
                        // End call button
                        _buildControlButton(
                          icon: Icons.call_end,
                          color: Colors.red,
                          backgroundColor: Colors.red.withOpacity(0.2),
                          onPressed: () async {
                            await callProvider.endCall();
                            if (mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required Color color,
    Color? backgroundColor,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.white.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon),
        color: color,
        iconSize: 28,
        onPressed: onPressed,
      ),
    );
  }

  String _getCallStatusText(CallState state) {
    switch (state) {
      case CallState.connecting:
        return 'Connecting...';
      case CallState.ringing:
        return 'Ringing...';
      case CallState.connected:
        return 'Connected';
      case CallState.reconnecting:
        return 'Reconnecting...';
      case CallState.ended:
        return 'Call ended';
      case CallState.none:
      default:
        return 'Ready';
    }
  }
}