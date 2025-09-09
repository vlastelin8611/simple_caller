import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ytalk/providers/call_provider.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/services/webrtc_service.dart';
import 'package:ytalk/widgets/user_avatar.dart';
import 'package:ytalk/screens/call_screen.dart';

class IncomingCallScreen extends StatefulWidget {
  final User caller;
  final Map<String, dynamic> offer;
  final CallType callType;
  final String chatId;

  const IncomingCallScreen({
    super.key,
    required this.caller,
    required this.offer,
    required this.callType,
    required this.chatId,
  });

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _slideController;
  late Animation<double> _pulseAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _setupCallProvider();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  void _setupAnimations() {
    // Pulse animation for avatar
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    )..repeat(reverse: true);
    
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    // Slide animation for controls
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOut,
    ));

    _slideController.forward();
  }

  void _setupCallProvider() {
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    callProvider.handleIncomingOffer(
      caller: widget.caller,
      offer: widget.offer,
      callType: widget.callType,
      chatId: widget.chatId,
    );
  }

  void _acceptCall() async {
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    
    try {
      await callProvider.acceptCall(
        caller: widget.caller,
        offer: widget.offer,
        callType: widget.callType,
        chatId: widget.chatId,
        currentUser: userProvider.currentUser,
      );
      
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const CallScreen()),
        );
      }
    } catch (e) {
      _showErrorSnackBar('Failed to accept call: $e');
    }
  }

  void _rejectCall() async {
    final callProvider = Provider.of<CallProvider>(context, listen: false);
    
    await callProvider.rejectCall(widget.caller.id);
    
    if (mounted) {
      Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.withOpacity(0.3),
              Colors.black,
              Colors.black,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with call info
              _buildHeader(),
              
              // Main content with caller info
              Expanded(
                child: _buildCallerInfo(),
              ),
              
              // Call controls
              _buildCallControls(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          Text(
            'Incoming ${widget.callType == CallType.video ? 'Video' : 'Voice'} Call',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.callType == CallType.video ? Icons.videocam : Icons.call,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  widget.callType == CallType.video ? 'Video' : 'Audio',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallerInfo() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Caller avatar with pulse animation
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.3),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: UserAvatar(
                    name: widget.caller.displayName,
                    size: 140,
                  ),
                ),
              );
            },
          ),
          
          const SizedBox(height: 32),
          
          // Caller name
          Text(
            widget.caller.displayName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          
          const SizedBox(height: 8),
          
          // Online status
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: widget.caller.isOnline ? Colors.green : Colors.grey,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.caller.isOnline ? 'Online' : 'Offline',
                style: TextStyle(
                  color: Colors.grey[300],
                  fontSize: 16,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Ringing indicator
          const Text(
            'Ringing...',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 18,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallControls() {
    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        padding: const EdgeInsets.all(32),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Reject call button
            _buildActionButton(
              icon: Icons.call_end,
              onPressed: _rejectCall,
              backgroundColor: Colors.red,
              size: 70,
            ),
            
            // Quick message button (optional)
            _buildActionButton(
              icon: Icons.message,
              onPressed: _sendQuickMessage,
              backgroundColor: Colors.grey[800]!,
              size: 60,
            ),
            
            // Accept call button
            _buildActionButton(
              icon: Icons.call,
              onPressed: _acceptCall,
              backgroundColor: Colors.green,
              size: 70,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onPressed,
    required Color backgroundColor,
    double size = 60,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: backgroundColor.withOpacity(0.4),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Icon(
          icon,
          color: Colors.white,
          size: size * 0.4,
        ),
      ),
    );
  }

  void _sendQuickMessage() {
    // Show quick message options
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Quick Reply',
                  style: TextStyle(
                    color: Colors.grey[300],
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                
                ...[
                  "I'll call you back",
                  "Can't talk right now",
                  "In a meeting",
                  "Send me a message",
                ].map((message) => ListTile(
                  title: Text(
                    message,
                    style: const TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    // TODO: Send quick message
                    _rejectCall();
                  },
                )).toList(),
              ],
            ),
          ),
        );
      },
    );
  }
}
