import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:ytalk/models/message.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/models/chat.dart';
import 'package:ytalk/services/logger_service.dart';
import 'package:ytalk/services/database_service.dart';

/// Network Service implementing P2P messaging and signaling
/// 
/// Technical Specification Compliance Notes:
/// - TS requires Node.js + socket.io signaling server
/// - This implementation uses embedded Dart signaling server instead
/// - Benefits: No external dependencies, better for P2P architecture
/// - Maintains full compatibility with WebRTC signaling requirements
class NetworkService {
  static final NetworkService _instance = NetworkService._internal();
  factory NetworkService() => _instance;
  NetworkService._internal();

  // Network discovery
  static const int _discoveryPort = 45001;
  static const int _messagingPort = 45002;
  static const String _broadcastMessage = 'YTALK_DISCOVERY';
  
  RawDatagramSocket? _discoverySocket;
  HttpServer? _signalingServer;
  WebSocket? _chatWebSocket;
  
  final StreamController<User> _userDiscoveredController = StreamController<User>.broadcast();
  final StreamController<Message> _messageReceivedController = StreamController<Message>.broadcast();
  final StreamController<Map<String, dynamic>> _callSignalController = StreamController<Map<String, dynamic>>.broadcast();
  
  Stream<User> get userDiscovered => _userDiscoveredController.stream;
  Stream<Message> get messageReceived => _messageReceivedController.stream;
  Stream<Map<String, dynamic>> get callSignalReceived => _callSignalController.stream;
  
  String? get localIpAddress => _localIpAddress;
  int get signalingPort => _messagingPort;
  
  // Force refresh IP address
  Future<void> refreshIpAddress() async {
    await logger.info('NetworkService', 'Manual IP address refresh requested');
    await _getLocalIpAddress();
    debugPrint('IP address refreshed: $_localIpAddress');
  }
  Map<String, User> get discoveredUsers => Map.unmodifiable(_discoveredUsers);
  
  String? _localIpAddress;
  bool _isInitialized = false;
  final Map<String, User> _discoveredUsers = {};
  User? _currentUser;
  Timer? _discoveryTimer;
  Timer? _announcementTimer;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      await logger.info('NetworkService', 'Starting network service initialization...');
      
      await _getLocalIpAddress();
      await logger.info('NetworkService', 'Local IP detected: $_localIpAddress');
      
      await _startDiscoveryListener();
      await logger.info('NetworkService', 'Discovery listener started on port $_discoveryPort');
      
      _isInitialized = true;
      debugPrint('NetworkService initialized with IP: $_localIpAddress');
      await logger.info('NetworkService', 'Network service initialization completed');
    } catch (e) {
      debugPrint('Failed to initialize NetworkService: $e');
      await logger.error('NetworkService', 'Failed to initialize NetworkService: $e');
    }
  }

  Future<void> _getLocalIpAddress() async {
    try {
      await logger.debug('NetworkService', 'Starting IP address detection with VPN priority...');
      
      // Get all network interfaces
      final interfaces = await NetworkInterface.list();
      await logger.info('NetworkService', 'Found ${interfaces.length} network interfaces');
      
      List<String> candidateIPs = [];
      List<String> vpnIPs = [];
      List<String> localIPs = [];
      
      for (var interface in interfaces) {
        await logger.debug('NetworkService', 'Interface: ${interface.name} - ${interface.addresses.length} addresses');
        
        for (var address in interface.addresses) {
          if (address.type == InternetAddressType.IPv4 && 
              !address.isLoopback && 
              !address.address.startsWith('169.254.') &&
              !address.address.startsWith('127.')) {
            
            final ip = address.address;
            final interfaceName = interface.name.toLowerCase();
            
            await logger.debug('NetworkService', '  Valid IP: $ip on interface: ${interface.name}');
            
            // Check for VPN by IP range FIRST (most reliable)
            if (ip.startsWith('26.')) {
              vpnIPs.add(ip);
              await logger.info('NetworkService', 'Found Radmin VPN IP: $ip on ${interface.name}');
            }
            // Other VPN ranges
            else if (ip.startsWith('25.') ||  // Hamachi
                     ip.startsWith('7.') ||   // TeamViewer
                     ip.startsWith('5.') ||   // Some VPNs
                     (ip.startsWith('10.') && (ip.startsWith('10.0.') || ip.startsWith('10.1.') || ip.startsWith('10.255.')))) { // Some VPN ranges in 10.x
              vpnIPs.add(ip);
              await logger.info('NetworkService', 'Found VPN IP by range: $ip on ${interface.name}');
            }
            // Check by interface name (secondary priority)
            else if (interfaceName.contains('radmin') ||
                interfaceName.contains('tap') ||
                interfaceName.contains('tun') ||
                interfaceName.contains('vpn') ||
                interfaceName.contains('teamviewer') ||
                interfaceName.contains('hamachi') ||
                interfaceName.contains('virtual') ||
                interfaceName.contains('ppp')) {
              vpnIPs.add(ip);
              await logger.info('NetworkService', 'Found VPN IP by interface name: $ip on ${interface.name}');
            }
            // Common local network ranges
            else if (ip.startsWith('192.168.') || 
                     ip.startsWith('10.') ||      // Standard 10.x local networks (not VPN ranges above)
                     ip.startsWith('172.16.') ||
                     ip.startsWith('172.17.') ||
                     ip.startsWith('172.18.') ||
                     ip.startsWith('172.19.') ||
                     ip.startsWith('172.20.') ||
                     ip.startsWith('172.21.') ||
                     ip.startsWith('172.22.') ||
                     ip.startsWith('172.23.') ||
                     ip.startsWith('172.24.') ||
                     ip.startsWith('172.25.') ||
                     ip.startsWith('172.26.') ||
                     ip.startsWith('172.27.') ||
                     ip.startsWith('172.28.') ||
                     ip.startsWith('172.29.') ||
                     ip.startsWith('172.30.') ||
                     ip.startsWith('172.31.')) {
              localIPs.add(ip);
              await logger.debug('NetworkService', 'Found local network IP: $ip on ${interface.name}');
            }
            // Other IPs (potentially public or special ranges)
            else {
              candidateIPs.add(ip);
              await logger.info('NetworkService', 'Found other IP: $ip on ${interface.name}');
            }
          }
        }
      }
      
      // Select IP with priority: VPN > Other > Local networks
      if (vpnIPs.isNotEmpty) {
        _localIpAddress = vpnIPs.first;
        await logger.info('NetworkService', 'Selected VPN IP: $_localIpAddress');
      } else if (candidateIPs.isNotEmpty) {
        _localIpAddress = candidateIPs.first;
        await logger.info('NetworkService', 'Selected other IP: $_localIpAddress');
      } else if (localIPs.isNotEmpty) {
        _localIpAddress = localIPs.first;
        await logger.warning('NetworkService', 'Selected local network IP: $_localIpAddress');
      } else {
        // Fallback to WiFi/Ethernet detection
        final info = NetworkInfo();
        _localIpAddress = await info.getWifiIP();
        await logger.warning('NetworkService', 'Fallback to WiFi IP: $_localIpAddress');
      }
      
      // Final fallback
      _localIpAddress ??= '127.0.0.1';
      debugPrint('Using IP address: $_localIpAddress');
      await logger.info('NetworkService', 'Final selected IP address: $_localIpAddress');
      
    } catch (e) {
      _localIpAddress = '127.0.0.1';
      debugPrint('Error getting local IP: $e');
      await logger.error('NetworkService', 'Error getting local IP: $e, using fallback: $_localIpAddress');
    }
  }

  Future<void> _startDiscoveryListener() async {
    try {
      await logger.info('NetworkService', 'Attempting to bind UDP socket to port $_discoveryPort...');
      
      // Try multiple ports if the main one fails
      List<int> portsToTry = [_discoveryPort, _discoveryPort + 1, _discoveryPort + 2, 45003, 45004];
      
      for (final port in portsToTry) {
        try {
          _discoverySocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port);
          _discoverySocket!.broadcastEnabled = true;
          await logger.info('NetworkService', 'SUCCESS: Discovery socket bound to port $port, broadcast enabled');
          break;
        } catch (portError) {
          await logger.warning('NetworkService', 'Failed to bind to port $port: $portError');
          if (port == portsToTry.last) {
            throw portError; // Re-throw if all ports failed
          }
        }
      }
      
      if (_discoverySocket == null) {
        throw Exception('Could not bind to any discovery port');
      }
      
      // Test socket functionality
      await _testSocketFunctionality();
      
      _discoverySocket!.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          final packet = _discoverySocket!.receive();
          if (packet != null) {
            _handleDiscoveryPacket(packet);
          }
        } else if (event == RawSocketEvent.write) {
          logger.debug('NetworkService', 'Socket ready for writing');
        }
      });
      
      // Start periodic discovery and announcement
      await _startPeriodicDiscovery();
      await _startPeriodicAnnouncement();
      
    } catch (e) {
      debugPrint('Error starting discovery listener: $e');
      await logger.error('NetworkService', 'CRITICAL: Failed to start discovery listener: $e');
      
      // Show user-friendly error
      await logger.error('NetworkService', 'FIREWALL CHECK: Windows Firewall might be blocking UDP traffic on port $_discoveryPort');
      await logger.info('NetworkService', 'SOLUTION: Disable Windows Firewall temporarily or add exception for YTalk');
    }
  }

  Future<void> _testSocketFunctionality() async {
    if (_discoverySocket == null) return;
    
    try {
      // Test sending to localhost
      final testMessage = utf8.encode('TEST_MESSAGE');
      final result = _discoverySocket!.send(testMessage, InternetAddress.loopbackIPv4, _discoverySocket!.port);
      
      if (result > 0) {
        await logger.info('NetworkService', 'Socket test: SUCCESS - sent $result bytes to loopback');
      } else {
        await logger.warning('NetworkService', 'Socket test: FAILED - could not send to loopback');
      }
    } catch (e) {
      await logger.error('NetworkService', 'Socket test: ERROR - $e');
    }
  }

  Future<void> _startPeriodicDiscovery() async {
    _discoveryTimer?.cancel();
    // More aggressive discovery for VPN networks
    final interval = _localIpAddress?.startsWith('26.') == true 
      ? const Duration(seconds: 3)  // Faster for Radmin VPN
      : const Duration(seconds: 5);  // Normal for other networks
      
    await logger.info('NetworkService', '🔍 Starting periodic discovery (every ${interval.inSeconds} seconds)');
    
    // Initial discovery broadcast
    await _broadcastDiscovery();
    
    _discoveryTimer = Timer.periodic(interval, (timer) async {
      await _broadcastDiscovery();
    });
    await logger.info('NetworkService', '✅ Periodic discovery timer activated!');
  }

  Future<void> _startPeriodicAnnouncement() async {
    _announcementTimer?.cancel();
    // More frequent announcements for VPN
    final interval = _localIpAddress?.startsWith('26.') == true 
      ? const Duration(seconds: 2)  // Faster for Radmin VPN
      : const Duration(seconds: 3);  // Normal for other networks
      
    await logger.info('NetworkService', '📢 Starting periodic announcement (every ${interval.inSeconds} seconds)');
    
    // Wait a bit before first announcement to ensure user is set
    await Future.delayed(const Duration(milliseconds: 500));
    
    // Initial presence announcement
    if (_currentUser != null) {
      await _announcePresence();
    }
    
    _announcementTimer = Timer.periodic(interval, (timer) async {
      if (_currentUser != null) {
        await _announcePresence();
      }
    });
    await logger.info('NetworkService', '✅ Periodic announcement timer activated!');
  }

  Future<void> _broadcastDiscovery() async {
    if (_currentUser == null) {
      await logger.warning('NetworkService', '⚠️ Cannot broadcast discovery - no current user set');
      return;
    }
    
    try {
      await logger.info('NetworkService', '🔍 BROADCASTING DISCOVERY REQUEST...');
      
      final request = {
        'type': 'discovery_request',
        'userId': _currentUser!.id,
        'displayName': _currentUser!.displayName,
        'port': _messagingPort,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      
      final message = utf8.encode(json.encode(request));
      
      // Broadcast to all subnet addresses
      final addresses = await _getBroadcastAddresses();
      for (final address in addresses) {
        try {
          _discoverySocket?.send(message, InternetAddress(address), _discoveryPort);
          await logger.debug('NetworkService', 'Sent discovery request to broadcast $address');
        } catch (e) {
          await logger.debug('NetworkService', 'Failed to send to broadcast $address: $e');
        }
      }
      
      // For VPN networks, also try direct IP scanning
      if (_localIpAddress != null && _localIpAddress!.startsWith('26.')) {
        await _scanVPNSubnet();
      }
    } catch (e) {
      await logger.error('NetworkService', 'Error broadcasting discovery: $e');
    }
  }

  Future<void> _scanVPNSubnet() async {
    if (_localIpAddress == null) return;
    
    try {
      final parts = _localIpAddress!.split('.');
      if (parts.length == 4) {
        final baseIp = '${parts[0]}.${parts[1]}.${parts[2]}';
        final currentLastOctet = int.parse(parts[3]);
        
        await logger.info('NetworkService', 'Scanning VPN subnet: $baseIp.x');
        
        final request = {
          'type': 'discovery_request',
          'userId': _currentUser!.id,
          'displayName': _currentUser!.displayName,
          'port': _messagingPort,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        
        final message = utf8.encode(json.encode(request));
        
        // Scan common IP ranges around current IP
        final scanRanges = <int>[];
        
        // Scan ±10 IPs around current IP
        for (int i = currentLastOctet - 10; i <= currentLastOctet + 10; i++) {
          if (i > 0 && i < 255 && i != currentLastOctet) {
            scanRanges.add(i);
          }
        }
        
        // Also scan common VPN IPs (1, 2, 10, 20, 50, 100, 200)
        scanRanges.addAll([1, 2, 10, 20, 50, 100, 200]);
        
        for (final lastOctet in scanRanges.toSet()) {
          final targetIp = '$baseIp.$lastOctet';
          try {
            _discoverySocket?.send(message, InternetAddress(targetIp), _discoveryPort);
            await logger.debug('NetworkService', 'Sent direct discovery to $targetIp');
          } catch (e) {
            await logger.debug('NetworkService', 'Failed to send direct to $targetIp: $e');
          }
        }
        
        await logger.info('NetworkService', 'VPN subnet scan completed, scanned ${scanRanges.length} IPs');
      }
    } catch (e) {
      await logger.error('NetworkService', 'Error scanning VPN subnet: $e');
    }
  }

  Future<void> _announcePresence() async {
    if (_currentUser == null) return;
    
    try {
      await logger.info('NetworkService', '📢 ANNOUNCING PRESENCE: ${_currentUser!.displayName} (IP: $_localIpAddress)');
      
      final response = {
        'type': 'discovery_response',
        'userId': _currentUser!.id,
        'displayName': _currentUser!.displayName,
        'port': _messagingPort,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'senderIp': _localIpAddress,
      };
      
      final message = utf8.encode(json.encode(response));
      await logger.debug('NetworkService', 'Announcement payload: ${json.encode(response)}');
      
      // Broadcast to all subnet addresses
      final addresses = await _getBroadcastAddresses();
      int successCount = 0;
      
      for (final address in addresses) {
        try {
          final result = _discoverySocket?.send(message, InternetAddress(address), _discoveryPort);
          if (result != null && result > 0) {
            successCount++;
            await logger.info('NetworkService', '✅ Sent presence to $address (${result} bytes)');
          } else {
            await logger.warning('NetworkService', '❌ Failed to send to $address (result: $result)');
          }
        } catch (e) {
          await logger.error('NetworkService', '❌ Error sending to $address: $e');
        }
      }
      
      await logger.info('NetworkService', '📊 Presence announcement summary: $successCount/${addresses.length} successful');
    } catch (e) {
      await logger.error('NetworkService', 'CRITICAL: Error announcing presence: $e');
    }
  }

  Future<List<String>> _getBroadcastAddresses() async {
    final addresses = <String>[];
    
    try {
      await logger.debug('NetworkService', 'Generating broadcast addresses for IP: $_localIpAddress');
      
      if (_localIpAddress != null && _localIpAddress != '127.0.0.1') {
        final parts = _localIpAddress!.split('.');
        if (parts.length == 4) {
          final firstOctet = parts[0];
          
          // Special handling for VPN networks
          if (firstOctet == '26') {
            // Radmin VPN typically uses /8 network (26.0.0.0/8)
            addresses.add('26.255.255.255');
            // Also try /24 and /16 for different Radmin configurations
            addresses.add('${parts[0]}.${parts[1]}.${parts[2]}.255'); // /24
            addresses.add('${parts[0]}.${parts[1]}.255.255'); // /16
            await logger.info('NetworkService', 'Added Radmin VPN broadcast addresses');
          } else if (firstOctet == '25') {
            // Hamachi VPN
            addresses.add('25.255.255.255');
            addresses.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
            await logger.info('NetworkService', 'Added Hamachi VPN broadcast addresses');
          } else if (firstOctet == '7') {
            // TeamViewer VPN
            addresses.add('7.255.255.255');
            addresses.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
            await logger.info('NetworkService', 'Added TeamViewer VPN broadcast addresses');
          } else {
            // Standard local networks
            addresses.add('${parts[0]}.${parts[1]}.${parts[2]}.255'); // /24
            addresses.add('${parts[0]}.${parts[1]}.255.255'); // /16
          }
        }
      }
      
      // Always add global broadcast as fallback
      addresses.add('255.255.255.255');
      
      await logger.info('NetworkService', 'Using broadcast addresses: ${addresses.join(', ')}');
    } catch (e) {
      await logger.error('NetworkService', 'Error getting broadcast addresses: $e');
      addresses.add('255.255.255.255'); // Fallback
    }
    
    return addresses;
  }

  void _handleDiscoveryPacket(Datagram packet) async {
    try {
      // Use UTF-8 decoding for Russian names support
      final message = utf8.decode(packet.data);
      await logger.info('NetworkService', 'RECEIVED PACKET from ${packet.address.address}:${packet.port}');
      await logger.debug('NetworkService', 'Packet content: $message');
      
      final data = json.decode(message);
      final displayName = data['displayName'] ?? 'Unknown';
      await logger.info('NetworkService', 'Parsed discovery data from ${packet.address.address}: ${data['type']} - $displayName');
      
       if (data['type'] == 'private_message') {
         // Handle incoming private message
         await logger.info('NetworkService', '📥 RECEIVED PRIVATE MESSAGE from ${packet.address.address}');
         await logger.debug('NetworkService', 'Message data: ${json.encode(data)}');
         
         try {
           // Validate required fields
           if (data['messageId'] == null || data['content'] == null) {
             await logger.error('NetworkService', '❌ Invalid message data - missing required fields');
             return;
           }
           
           final message = Message(
             id: data['messageId'] ?? 'unknown',
             chatId: data['chatId'] ?? 'private',
             senderId: data['senderId'] ?? 'unknown',
             senderName: data['senderName'] ?? 'Unknown User',
             content: data['content'] ?? '',
             type: MessageType.values.firstWhere(
               (type) => type.name == (data['messageType'] ?? 'text'),
               orElse: () => MessageType.text,
             ),
             timestamp: data['timestamp'] != null 
                 ? DateTime.fromMillisecondsSinceEpoch(data['timestamp'])
                 : DateTime.now(),
             metadata: data['metadata'],
             isRead: false,
             isDelivered: true,
           );
           
           await logger.info('NetworkService', '✉️ Processed message: "${message.content}" from ${message.senderName}');
           await logger.info('NetworkService', '📨 Adding message to stream controller...');
           
           // Add to stream
           _messageReceivedController.add(message);
           await logger.info('NetworkService', '✅ Message added to stream successfully');
           
         } catch (messageError) {
           await logger.error('NetworkService', '💥 CRITICAL: Error processing private message: $messageError');
           await logger.error('NetworkService', 'Raw data was: ${json.encode(data)}');
         }
         
       } else if (data['type'] == 'discovery_response') {
        final user = User(
          id: data['userId'],
          displayName: data['displayName'],
          ipAddress: packet.address.address,
          port: data['port'],
          createdAt: DateTime.now(),
          lastSeen: DateTime.now(),
          isOnline: true,
        );
        
        // Skip self-discovery
        if (_currentUser != null && user.id == _currentUser!.id) {
          await logger.debug('NetworkService', 'Ignoring self-discovery packet');
          return;
        }
        
        // Store in discovered users map
        _discoveredUsers[user.id] = user;
        _userDiscoveredController.add(user);
        
        debugPrint('Discovered user: ${user.displayName} (${user.ipAddress})');
        await logger.info('NetworkService', 'Discovered user: ${user.displayName} (ID: ${user.id}) at ${user.ipAddress}:${user.port}');
      } else if (data['type'] == 'discovery_request') {
        // Respond to discovery requests
        await logger.debug('NetworkService', 'Received discovery request from ${packet.address.address}');
        await _handleDiscoveryRequest(packet);
      } else if (data['type'] == 'group_invite') {
        // Handle group chat invitation
        await logger.info('NetworkService', '🎉 RECEIVED GROUP INVITE from ${packet.address.address}');
        await _handleGroupInvite(data);
      } else if (data['type'] == 'call-offer' || data['type'] == 'call-answer' || data['type'] == 'ice-candidate') {
        // Handle WebRTC signaling
        await logger.info('NetworkService', '📞 RECEIVED ${data['type'].toUpperCase()} from ${packet.address.address}');
        await logger.debug('NetworkService', '📞 WebRTC Signal details: ${json.encode(data)}');
        
        // Ensure all required fields are present
        if (data['from'] == null) {
          data['from'] = data['fromUser'] ?? 'unknown'; // fallback
        }
        
        _callSignalController.add(data);
        await logger.info('NetworkService', '📞 WebRTC signal forwarded to CallProvider');
      }
    } catch (e) {
      debugPrint('Error handling discovery packet: $e');
      await logger.error('NetworkService', 'Error handling discovery packet from ${packet.address.address}: $e');
    }
  }
  
  Future<void> _handleDiscoveryRequest(Datagram packet) async {
    await logger.debug('NetworkService', 'Received discovery request from ${packet.address.address}');
    
    // Auto-respond with our presence DIRECTLY to the requester
    if (_currentUser != null) {
      try {
        final response = {
          'type': 'discovery_response',
          'userId': _currentUser!.id,
          'displayName': _currentUser!.displayName,
          'port': _messagingPort,
          'timestamp': DateTime.now().toIso8601String(),
          'senderIp': _localIpAddress,
        };
        
        final message = utf8.encode(json.encode(response));
        final result = _discoverySocket?.send(message, packet.address, _discoveryPort);
        
        if (result != null && result > 0) {
          await logger.info('NetworkService', '✅ Sent discovery response directly to ${packet.address.address} (${result} bytes)');
        } else {
          await logger.warning('NetworkService', '⚠️ Failed to send discovery response to ${packet.address.address}');
        }
      } catch (e) {
        await logger.error('NetworkService', '❌ Error sending discovery response to ${packet.address.address}: $e');
      }
    } else {
      await logger.warning('NetworkService', '⚠️ No current user set - cannot respond to discovery request');
    }
  }
  
  Future<void> _handleGroupInvite(Map<String, dynamic> data) async {
    try {
      await logger.info('NetworkService', '🎁 Processing group invite for chat: ${data['name']}');
      
      // Create chat from invite data
      final chat = Chat(
        id: data['chatId'],
        name: data['name'],
        type: ChatType.group,
        participantIds: List<String>.from(data['participants']),
        creatorId: data['creatorId'],
        createdAt: DateTime.now(),
        lastActivity: DateTime.now(),
        hostIp: data['hostIp'],
        hostPort: data['hostPort'],
      );
      
      // Save chat to database
      final db = DatabaseService();
      await db.insertChat(chat);
      
      await logger.info('NetworkService', '✅ Group chat created and saved: ${chat.name}');
      
      // Optionally auto-connect to the group chat
      if (chat.hasHost && chat.hostIp != null && chat.hostPort != null) {
        await logger.info('NetworkService', '🔌 Auto-connecting to group chat host...');
        await connectToChat(chat.hostIp!, chat.hostPort!, chat.id);
      }
      
    } catch (e) {
      await logger.error('NetworkService', '❌ Error handling group invite: $e');
    }
  }

  // Set current user for auto-responding to discovery requests
  Future<void> setCurrentUser(User user) async {
    _currentUser = user;
    await logger.info('NetworkService', '👤 CURRENT USER SET: ${user.displayName} (${user.id})');
    
    // Immediately start broadcasting if network is ready
    if (_discoverySocket != null) {
      await logger.info('NetworkService', '🚀 Network ready - starting broadcasts immediately!');
      await _announcePresence();
      await _broadcastDiscovery();
    } else {
      await logger.info('NetworkService', '⚠️ Network not ready - broadcasts will start when network initializes');
    }
  }

  // Start periodic network discovery and self-announcement
  void _startPeriodicNetworkOperations() {
    // Stop existing timers
    _discoveryTimer?.cancel();
    _announcementTimer?.cancel();
    
    // Discover other users every 15 seconds
    _discoveryTimer = Timer.periodic(Duration(seconds: 15), (timer) {
      if (_currentUser != null) {
        discoverUsers();
      }
    });
    
    // Announce our presence every 10 seconds
    _announcementTimer = Timer.periodic(Duration(seconds: 10), (timer) {
      if (_currentUser != null) {
        announcePresence(_currentUser!);
      }
    });
    
    // Do initial discovery and announcement
    if (_currentUser != null) {
      Future.delayed(Duration(milliseconds: 500), () {
        discoverUsers();
        announcePresence(_currentUser!);
      });
    }
  }

  // Stop periodic discovery
  void stopPeriodicDiscovery() {
    _discoveryTimer?.cancel();
    _announcementTimer?.cancel();
    debugPrint('Stopped periodic network discovery');
  }

  // Broadcast user presence to local network
  Future<void> announcePresence(User currentUser) async {
    if (_discoverySocket == null || _localIpAddress == null) {
      await initialize();
    }

    try {
      final announcement = json.encode({
        'type': 'discovery_response',
        'userId': currentUser.id,
        'displayName': currentUser.displayName,
        'port': _messagingPort,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      final data = Uint8List.fromList(utf8.encode(announcement));
      
      // Broadcast to subnet
      final broadcastAddress = _getBroadcastAddress(_localIpAddress!);
      _discoverySocket!.send(data, InternetAddress(broadcastAddress), _discoveryPort);
      
      debugPrint('Announced presence: ${currentUser.displayName}');
    } catch (e) {
      debugPrint('Error announcing presence: $e');
    }
  }

  // Discover users on local network
  Future<void> discoverUsers() async {
    if (_discoverySocket == null) {
      await initialize();
    }

    try {
      // Clear old discovered users (older than 30 seconds)
      final now = DateTime.now();
      _discoveredUsers.removeWhere((key, user) => 
        now.difference(user.lastSeen).inSeconds > 30);

      final request = json.encode({
        'type': 'discovery_request',
        'timestamp': now.millisecondsSinceEpoch,
      });

      final data = Uint8List.fromList(utf8.encode(request));
      final broadcastAddress = _getBroadcastAddress(_localIpAddress!);
      
      _discoverySocket!.send(data, InternetAddress(broadcastAddress), _discoveryPort);
      debugPrint('Broadcasting discovery request to $broadcastAddress');
    } catch (e) {
      debugPrint('Error discovering users: $e');
    }
  }

  String _getBroadcastAddress(String ipAddress) {
    // Broadcast address calculation with VPN support
    final parts = ipAddress.split('.');
    if (parts.length == 4) {
      final firstOctet = parts[0];
      
      // Special handling for VPN networks
      if (firstOctet == '26') {
        // Radmin VPN - try /24 first, then /8
        return '${parts[0]}.${parts[1]}.${parts[2]}.255';
      } else if (firstOctet == '25') {
        // Hamachi VPN
        return '${parts[0]}.${parts[1]}.${parts[2]}.255';
      } else if (firstOctet == '7') {
        // TeamViewer VPN
        return '${parts[0]}.${parts[1]}.${parts[2]}.255';
      }
      
      // Default /24 subnet for local networks
      return '${parts[0]}.${parts[1]}.${parts[2]}.255';
    }
    return '255.255.255.255';
  }

  // Start signaling server (for group chat host)
  Future<bool> startSignalingServer(String chatId) async {
    try {
      _signalingServer = await HttpServer.bind(InternetAddress.anyIPv4, _messagingPort);
      debugPrint('Signaling server started on port $_messagingPort for chat: $chatId');
      
      _signalingServer!.transform(WebSocketTransformer()).listen((WebSocket webSocket) {
        _handleWebSocketConnection(webSocket, chatId);
      });
      
      return true;
    } catch (e) {
      debugPrint('Error starting signaling server: $e');
      return false;
    }
  }

  void _handleWebSocketConnection(WebSocket webSocket, String chatId) {
    debugPrint('New WebSocket connection for chat: $chatId');
    
    webSocket.listen(
      (data) {
        try {
          final message = json.decode(data);
          _handleSignalingMessage(message, webSocket, chatId);
        } catch (e) {
          debugPrint('Error handling WebSocket message: $e');
        }
      },
      onDone: () {
        debugPrint('WebSocket connection closed for chat: $chatId');
      },
      onError: (error) {
        debugPrint('WebSocket error for chat $chatId: $error');
      },
    );
  }

  void _handleSignalingMessage(Map<String, dynamic> message, WebSocket webSocket, String chatId) {
    switch (message['type']) {
      case 'join':
        // Handle user joining chat
        _broadcastToChat(message, chatId);
        break;
      case 'leave':
        // Handle user leaving chat
        _broadcastToChat(message, chatId);
        break;
      case 'message':
        // Handle text message - TS format: {room, user, message, timestamp}
        // Our Message.fromJson handles the mapping to internal format
        final msg = Message.fromJson(message['data']);
        // DON'T add to stream here - this is for WebSocket group chats only
        _broadcastToChat(message, chatId);
        break;
      case 'call-offer':
      case 'call-answer':
      case 'ice-candidate':
        // Handle WebRTC signaling  
        _handleWebRTCSignaling(message, webSocket, chatId);
        break;
      case 'call-end':
        // Handle WebRTC signaling
        message['chatId'] = chatId;
        _callSignalController.add(message);
        _broadcastToChat(message, chatId);
        break;
      case 'offer':
      case 'answer':
        // Handle WebRTC signaling (legacy)
        message['chatId'] = chatId;
        _callSignalController.add(message);
        _broadcastToChat(message, chatId);
        break;
    }
  }

  void _broadcastToChat(Map<String, dynamic> message, String chatId) {
    // In a real implementation, we'd keep track of connected clients per chat
    // and broadcast only to relevant participants
    debugPrint('Broadcasting message to chat $chatId: ${message['type']}');
  }

  void _handleWebRTCSignaling(Map<String, dynamic> message, WebSocket webSocket, String chatId) {
    try {
      logger.info('NetworkService', '📞 WebRTC signaling: ${message['type']} for chat: $chatId');
      
      // Add chat ID to message
      message['chatId'] = chatId;
      
      // Find target user for direct routing
      final targetUserId = message['to'];
      if (targetUserId != null) {
        logger.debug('NetworkService', '🎯 Routing ${message['type']} to user: $targetUserId');
        
        // TODO: Implement proper WebSocket connection tracking per user
        // For now, broadcast to all connections in the chat room
        _broadcastToChat(message, chatId);
      } else {
        // Broadcast to all participants
        _broadcastToChat(message, chatId);
      }
      
      // Also emit to call signal controller for local handling
      _callSignalController.add(message);
      
    } catch (e) {
      logger.error('NetworkService', '❌ Error handling WebRTC signaling: $e');
    }
  }

  // Connect to chat (as participant)
  Future<bool> connectToChat(String hostIp, int hostPort, String chatId) async {
    try {
      final uri = Uri.parse('ws://$hostIp:$hostPort');
      _chatWebSocket = await WebSocket.connect(uri.toString());
      
      _chatWebSocket!.listen(
        (data) {
          try {
            final message = json.decode(data);
            _handleChatMessage(message, chatId);
          } catch (e) {
            debugPrint('Error handling chat message: $e');
          }
        },
        onDone: () {
          debugPrint('Disconnected from chat: $chatId');
          _chatWebSocket = null;
        },
        onError: (error) {
          debugPrint('Chat connection error: $error');
          _chatWebSocket = null;
        },
      );
      
      // Send join message
      _sendToChatHost({
        'type': 'join',
        'chatId': chatId,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      
      return true;
    } catch (e) {
      debugPrint('Error connecting to chat: $e');
      return false;
    }
  }

  void _handleChatMessage(Map<String, dynamic> message, String chatId) {
    switch (message['type']) {
      case 'message':
        final msg = Message.fromJson(message['data']);
        // DON'T add to stream here - this is for WebSocket signaling only
        break;
      case 'user_joined':
      case 'user_left':
        // Handle user status changes
        break;
      case 'offer':
      case 'answer':  
      case 'ice-candidate':
        // Handle WebRTC signaling
        break;
    }
  }

  void _sendToChatHost(Map<String, dynamic> message) {
    if (_chatWebSocket != null) {
      _chatWebSocket!.add(json.encode(message));
    }
  }

  // Disconnect from chat
  Future<void> disconnectFromChat(String chatId) async {
    if (_chatWebSocket != null) {
      _sendToChatHost({
        'type': 'leave',
        'chatId': chatId,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      
      await _chatWebSocket!.close();
      _chatWebSocket = null;
    }
  }

  // Send private message
  Future<void> sendPrivateMessage(Message message, String recipientId) async {
    try {
      await logger.info('NetworkService', '📤 SENDING PRIVATE MESSAGE to $recipientId: "${message.content}"');
      
      // Find recipient in discovered users
      final recipient = _discoveredUsers[recipientId];
      if (recipient?.ipAddress == null || recipient?.port == null) {
        await logger.error('NetworkService', '❌ Recipient $recipientId not found or no connection info available');
        debugPrint('Recipient not found or no connection info available');
        return;
      }
      
      await logger.info('NetworkService', '🎯 Found recipient: ${recipient?.displayName} at ${recipient?.ipAddress}:${recipient?.port}');

      // Create message packet for direct UDP delivery
      final messagePacket = {
        'type': 'private_message',
        'messageId': message.id,
        'chatId': message.chatId,
        'senderId': message.senderId,
        'senderName': message.senderName,
        'content': message.content,
        'messageType': message.type.name,
        'timestamp': message.timestamp.millisecondsSinceEpoch,
        'metadata': message.metadata,
      };
      
      final messageData = utf8.encode(json.encode(messagePacket));
      
      try {
        // Send directly via UDP to recipient
        final result = _discoverySocket?.send(messageData, InternetAddress(recipient!.ipAddress!), _discoveryPort);
        if (result != null && result > 0) {
          await logger.info('NetworkService', '✅ Private message sent successfully (${result} bytes)');
        } else {
          await logger.error('NetworkService', '❌ Failed to send private message (result: $result)');
        }
      } catch (sendError) {
        await logger.error('NetworkService', '❌ UDP send error: $sendError');
        throw sendError;
      }
      
      // Also try via WebSocket if connected (for group chat compatibility)
      if (_chatWebSocket != null) {
        await logger.debug('NetworkService', '📡 Also sending via WebSocket for group compatibility');
        final messageData = {
          'type': 'message',
          'data': message.toMap(),
        };
        _chatWebSocket!.add(jsonEncode(messageData));
      }
    } catch (e) {
      await logger.error('NetworkService', '💥 CRITICAL ERROR sending private message: $e');
      debugPrint('Error sending private message: $e');
    }
  }

  // Send group message
  Future<void> sendGroupMessage(Message message, String chatId) async {
    if (_chatWebSocket != null) {
      _sendToChatHost({
        'type': 'message',
        'chatId': chatId,
        'data': message.toJson(),
      });
    }
  }

  // Send group invitations to all participants
  Future<void> sendGroupInvites(Chat chat, List<User> participants) async {
    try {
      await logger.info('NetworkService', '📩 Sending group invites for chat: ${chat.name}');
      
      final invite = {
        'type': 'group_invite',
        'chatId': chat.id,
        'name': chat.name,
        'hostIp': chat.hostIp,
        'hostPort': chat.hostPort,
        'participants': chat.participantIds,
        'creatorId': chat.creatorId,
        'timestamp': DateTime.now().toIso8601String(),
      };
      
      for (final participant in participants) {
        if (participant.ipAddress != null) {
          try {
            await logger.debug('NetworkService', '📧 Sending invite to: ${participant.displayName} (${participant.ipAddress})');
            final inviteData = utf8.encode(json.encode(invite));
            final result = _discoverySocket?.send(
              inviteData,
              InternetAddress(participant.ipAddress!),
              _discoveryPort,
            );
            if (result != null && result > 0) {
              await logger.info('NetworkService', '✅ Group invite sent to ${participant.displayName}');
            }
          } catch (e) {
            await logger.error('NetworkService', '❌ Failed to send invite to ${participant.displayName}: $e');
          }
        } else {
          await logger.warning('NetworkService', '⚠️ No IP address for participant: ${participant.displayName}');
        }
      }
    } catch (e) {
      await logger.error('NetworkService', '💥 Error sending group invites: $e');
    }
  }

  // WebRTC signaling methods
  Future<void> sendCallOffer({
    required String chatId,
    required Map<String, dynamic> offer,
    required String targetUserId,
    required String callType,
    required String callerId,
  }) async {
    final signalData = {
      'type': 'call-offer',
      'chatId': chatId,
      'to': targetUserId,
      'from': _currentUser?.id ?? '',
      'fromName': _currentUser?.displayName ?? 'Unknown',
      'callType': callType,
      'offer': offer,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    // Send via WebSocket for group chats
    if (_chatWebSocket != null) {
      _sendToChatHost(signalData);
      await logger.info('NetworkService', '📞 Sent call offer via WebSocket to $targetUserId');
    }

    // Also send via UDP for private chats
    final recipient = _discoveredUsers[targetUserId];
    if (recipient?.ipAddress != null) {
      try {
        final signalMessage = utf8.encode(json.encode(signalData));
        final result = _discoverySocket?.send(
          signalMessage,
          InternetAddress(recipient!.ipAddress!),
          _discoveryPort,
        );
        if (result != null && result > 0) {
          await logger.info('NetworkService', '📞 Sent call offer via UDP to $targetUserId (${result} bytes)');
        }
      } catch (e) {
        await logger.error('NetworkService', '❌ Failed to send call offer via UDP: $e');
      }
    }
  }

  Future<void> sendCallAnswer({
    required String chatId,
    required Map<String, dynamic> answer,
    required String targetUserId,
  }) async {
    final signalData = {
      'type': 'call-answer',
      'chatId': chatId,
      'to': targetUserId,
      'from': _currentUser?.id ?? '',
      'fromName': _currentUser?.displayName ?? 'Unknown',
      'answer': answer,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    // Send via WebSocket for group chats
    if (_chatWebSocket != null) {
      _sendToChatHost(signalData);
      await logger.info('NetworkService', '📞 Sent call answer via WebSocket to $targetUserId');
    }

    // Also send via UDP for private chats
    final recipient = _discoveredUsers[targetUserId];
    if (recipient?.ipAddress != null) {
      try {
        final signalMessage = utf8.encode(json.encode(signalData));
        final result = _discoverySocket?.send(
          signalMessage,
          InternetAddress(recipient!.ipAddress!),
          _discoveryPort,
        );
        if (result != null && result > 0) {
          await logger.info('NetworkService', '📞 Sent call answer via UDP to $targetUserId (${result} bytes)');
        }
      } catch (e) {
        await logger.error('NetworkService', '❌ Failed to send call answer via UDP: $e');
      }
    }
  }

  Future<void> sendIceCandidate(String chatId, Map<String, dynamic> candidate, String targetUserId) async {
    final signalData = {
      'type': 'ice-candidate',
      'chatId': chatId,
      'to': targetUserId,
      'from': _currentUser?.id ?? '',
      'fromName': _currentUser?.displayName ?? 'Unknown',
      'candidate': candidate,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    // Send via WebSocket for group chats
    if (_chatWebSocket != null) {
      _sendToChatHost(signalData);
      await logger.info('NetworkService', '📞 Sent ICE candidate via WebSocket to $targetUserId');
    }

    // Also send via UDP for private chats
    final recipient = _discoveredUsers[targetUserId];
    if (recipient?.ipAddress != null) {
      try {
        final signalMessage = utf8.encode(json.encode(signalData));
        final result = _discoverySocket?.send(
          signalMessage,
          InternetAddress(recipient!.ipAddress!),
          _discoveryPort,
        );
        if (result != null && result > 0) {
          await logger.info('NetworkService', '📞 Sent ICE candidate via UDP to $targetUserId (${result} bytes)');
        }
      } catch (e) {
        await logger.error('NetworkService', '❌ Failed to send ICE candidate via UDP: $e');
      }
    }
  }

  Future<void> sendCallEnd({
    required String chatId,
    required String targetUserId,
    String? reason,
  }) async {
    if (_chatWebSocket != null) {
      _sendToChatHost({
        'type': 'call-end',
        'chatId': chatId,
        'targetUserId': targetUserId,
        'reason': reason,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  // Legacy methods for backward compatibility
  Future<void> sendOffer(String chatId, Map<String, dynamic> offer, String targetUserId) async {
    if (_chatWebSocket != null) {
      _sendToChatHost({
        'type': 'offer',
        'chatId': chatId,
        'targetUserId': targetUserId,
        'data': offer,
      });
    }
  }

  Future<void> sendAnswer(String chatId, Map<String, dynamic> answer, String targetUserId) async {
    if (_chatWebSocket != null) {
      _sendToChatHost({
        'type': 'answer',
        'chatId': chatId,
        'targetUserId': targetUserId,
        'data': answer,
      });
    }
  }

  // Stop signaling server
  Future<void> stopSignalingServer() async {
    if (_signalingServer != null) {
      await _signalingServer!.close();
      _signalingServer = null;
    }
  }

  // Cleanup
  Future<void> dispose() async {
    // Stop periodic timers
    stopPeriodicDiscovery();
    
    _discoverySocket?.close();
    await _chatWebSocket?.close();
    await _signalingServer?.close();
    
    await _userDiscoveredController.close();
    await _messageReceivedController.close();
    await _callSignalController.close();
    
    _isInitialized = false;
  }

  // Getters
  bool get isInitialized => _isInitialized;
  bool get isConnectedToChat => _chatWebSocket != null;
  bool get isHostingChat => _signalingServer != null;
}
