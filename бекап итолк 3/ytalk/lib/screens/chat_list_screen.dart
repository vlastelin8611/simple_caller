import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/providers/chat_provider.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/call_manager.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/models/chat.dart';
import 'package:ytalk/screens/chat_screen.dart';
import 'package:ytalk/widgets/user_avatar.dart';
import 'package:ytalk/widgets/contact_list_dialog.dart';
import 'package:ytalk/widgets/create_group_dialog.dart';
import 'package:ytalk/screens/settings_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  bool _showQRScanner = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _startNetworkServices();
    _initializeCallManager();
  }

  @override
  void dispose() {
    _qrController?.dispose();
    super.dispose();
  }

  void _loadInitialData() async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    
    await Future.wait([
      chatProvider.loadChats(),
      userProvider.loadContacts(),
    ]);
  }

  void _startNetworkServices() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final networkService = NetworkService();
    
    if (userProvider.currentUser != null) {
      // NetworkService already handles periodic discovery and announcements
      // Just set up listeners
      
      // Listen for discovered users
      networkService.userDiscovered.listen((user) {
        userProvider.updateContactStatus(user.id, 
          isOnline: true, 
          ipAddress: user.ipAddress, 
          port: user.port
        );
        debugPrint('Updated contact status for: ${user.displayName}');
      });
      
      // Listen for received messages
      networkService.messageReceived.listen((message) {
        final chatProvider = Provider.of<ChatProvider>(context, listen: false);
        chatProvider.receiveMessage(message);
      });
    }
  }

  void _initializeCallManager() async {
    await CallManager().initialize(context);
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

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    _qrController = controller;
    controller.scannedDataStream.listen((scanData) {
      _handleQRScan(scanData.code);
    });
  }

  void _handleQRScan(String? data) async {
    if (data == null) return;

    _qrController?.pauseCamera();
    setState(() => _showQRScanner = false);

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final success = await userProvider.addContactFromQRCode(data);
    
    if (success) {
      _showSuccessSnackBar('Contact added successfully!');
    } else {
      _showErrorSnackBar(userProvider.errorMessage ?? 'Failed to add contact');
      userProvider.clearError();
    }
  }

  void _openChat(Chat chat) async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    await chatProvider.openChat(chat);
    
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ChatScreen(),
        ),
      );
    }
  }

  void _createPrivateChat() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    
    if (userProvider.contacts.isEmpty) {
      _showErrorSnackBar('No contacts available. Add contacts first.');
      return;
    }

    final selectedUser = await showDialog<User>(
      context: context,
      builder: (context) => ContactListDialog(contacts: userProvider.contacts),
    );

    if (selectedUser != null) {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      final chat = await chatProvider.createPrivateChat(selectedUser);
      
      if (chat != null) {
        _openChat(chat);
      } else {
        _showErrorSnackBar(chatProvider.errorMessage ?? 'Failed to create chat');
        chatProvider.clearError();
      }
    }
  }

  void _createGroupChat() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    
    if (userProvider.contacts.isEmpty) {
      _showErrorSnackBar('No contacts available. Add contacts first.');
      return;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => CreateGroupDialog(
        contacts: userProvider.contacts,
        currentUserId: userProvider.currentUser!.id,
      ),
    );

    if (result != null) {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      final chat = await chatProvider.createGroupChat(
        name: result['name'],
        participants: result['participants'],
        creatorId: userProvider.currentUser!.id,
      );
      
      if (chat != null) {
        _openChat(chat);
      } else {
        _showErrorSnackBar(chatProvider.errorMessage ?? 'Failed to create group');
        chatProvider.clearError();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showQRScanner) {
      return _buildQRScanner();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('YTalk'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => setState(() => _showQRScanner = true),
            tooltip: 'Scan QR Code',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'discover':
                  NetworkService().discoverUsers();
                  _showSuccessSnackBar('Searching for users...');
                  break;
                case 'settings':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const SettingsScreen()),
                  );
                  break;
              }
            },
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem<String>(
                  value: 'discover',
                  child: ListTile(
                    leading: Icon(Icons.search),
                    title: Text('Discover Users'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: ListTile(
                    leading: Icon(Icons.settings),
                    title: Text('Settings'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Consumer2<ChatProvider, UserProvider>(
        builder: (context, chatProvider, userProvider, child) {
          if (chatProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (chatProvider.chats.isEmpty) {
            return _buildEmptyState();
          }

          return RefreshIndicator(
            onRefresh: () => chatProvider.loadChats(),
            child: ListView.builder(
              itemCount: chatProvider.chats.length,
              itemBuilder: (context, index) {
                final chat = chatProvider.chats[index];
                return _buildChatTile(chat, userProvider);
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateChatOptions,
        child: const Icon(Icons.chat),
        tooltip: 'New Chat',
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 80,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 24),
            Text(
              'No chats yet',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start a conversation by tapping the + button',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _showCreateChatOptions,
              icon: const Icon(Icons.add),
              label: const Text('New Chat'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatTile(Chat chat, UserProvider userProvider) {
    // Get participant info for display
    String displayName = chat.name;
    bool isOnline = false;
    
    if (chat.isPrivate && chat.participantIds.isNotEmpty) {
      final participant = userProvider.getContactById(chat.participantIds.first);
      if (participant != null) {
        displayName = participant.displayName;
        isOnline = participant.isOnline;
      }
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: Stack(
          children: [
            UserAvatar(
              name: displayName,
              size: 50,
            ),
            if (chat.isPrivate)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: isOnline ? Colors.green : Colors.grey,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          displayName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Row(
          children: [
            if (chat.isGroup)
              Icon(
                Icons.group,
                size: 16,
                color: Colors.grey[600],
              ),
            if (chat.isGroup) const SizedBox(width: 4),
            Expanded(
              child: Text(
                chat.isGroup 
                  ? '${chat.participantIds.length} participants'
                  : isOnline ? 'Online' : 'Offline',
                style: TextStyle(
                  color: chat.isGroup 
                    ? Colors.grey[600]
                    : isOnline ? Colors.green : Colors.grey[600],
                ),
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _formatTime(chat.lastActivity),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 4),
            // TODO: Add unread message count
          ],
        ),
        onTap: () => _openChat(chat),
      ),
    );
  }

  Widget _buildQRScanner() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => setState(() => _showQRScanner = false),
        ),
      ),
      body: QRView(
        key: _qrKey,
        onQRViewCreated: _onQRViewCreated,
        overlay: QrScannerOverlayShape(
          borderColor: Theme.of(context).primaryColor,
          borderRadius: 10,
          borderLength: 30,
          borderWidth: 10,
          cutOutSize: 250,
        ),
      ),
    );
  }

  void _showCreateChatOptions() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Private Chat'),
                subtitle: const Text('Start a conversation with one person'),
                onTap: () {
                  Navigator.pop(context);
                  _createPrivateChat();
                },
              ),
              ListTile(
                leading: const Icon(Icons.group),
                title: const Text('Group Chat'),
                subtitle: const Text('Create a group conversation'),
                onTap: () {
                  Navigator.pop(context);
                  _createGroupChat();
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.qr_code_scanner),
                title: const Text('Scan QR Code'),
                subtitle: const Text('Add contact by scanning QR code'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _showQRScanner = true);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 7) {
      return '${dateTime.day}/${dateTime.month}';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'now';
    }
  }
}
