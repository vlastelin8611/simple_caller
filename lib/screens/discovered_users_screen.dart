import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/widgets/user_avatar.dart';
import 'package:ytalk/l10n/app_localizations.dart';
import 'dart:io';

class DiscoveredUsersScreen extends StatefulWidget {
  const DiscoveredUsersScreen({super.key});

  @override
  State<DiscoveredUsersScreen> createState() => _DiscoveredUsersScreenState();
}

class _DiscoveredUsersScreenState extends State<DiscoveredUsersScreen> {
  final NetworkService _networkService = NetworkService();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _startDiscovery();
    
    // Listen for newly discovered users
    _networkService.userDiscovered.listen((user) {
      if (mounted) {
        setState(() {
          // UI will rebuild and show the new user
        });
      }
    });
  }

  void _startDiscovery() async {
    setState(() => _isSearching = true);
    
    // Force IP refresh first
    await _networkService.refreshIpAddress();
    
    // Multiple discovery attempts for better results
    for (int i = 0; i < 3; i++) {
      await _networkService.discoverUsers();
      await Future.delayed(const Duration(milliseconds: 1000));
      if (mounted) setState(() {});
    }
    
    // Stop searching after 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    });
  }

  void _intensiveScan() async {
    setState(() => _isSearching = true);
    
    _showSnackBar('Intensive Radmin VPN scan started...', Colors.blue);
    
    // Force IP refresh
    await _networkService.refreshIpAddress();
    
    // Multiple intensive scans
    for (int i = 0; i < 5; i++) {
      await _networkService.discoverUsers();
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) setState(() {});
    }
    
    // Stop after 8 seconds
    Future.delayed(const Duration(seconds: 8), () {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    });
  }

  void _addContact(String userId) async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final user = _networkService.discoveredUsers[userId];
    
    if (user == null) return;

    // Generate the user's code for adding
    final code = '${user.displayName}#${_generateCodeForUser(user)}';
    final success = await userProvider.addContactFromTextCode(code);

    if (success) {
      _showSnackBar(AppLocalizations.of(context)!.contactAdded, Colors.green);
    } else {
      _showSnackBar(userProvider.errorMessage ?? 'Failed to add contact', Colors.red);
      userProvider.clearError();
    }
  }

  String _generateCodeForUser(user) {
    // Use the same algorithm as UserProvider.getTextCode()
    final hash = user.id.hashCode.abs();
    return (hash % 999999).toString().padLeft(6, '0');
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showLogsDialog() async {
    try {
      final logsDir = Directory('logs');
      if (!await logsDir.exists()) {
        _showSnackBar('Logs directory not found', Colors.red);
        return;
      }

      final logFiles = await logsDir.list().where((f) => f.path.endsWith('.log')).toList();
      if (logFiles.isEmpty) {
        _showSnackBar('No log files found', Colors.orange);
        return;
      }

      // Get the latest log file
      final latestLogFile = logFiles.cast<File>().reduce((a, b) => 
        a.lastModifiedSync().isAfter(b.lastModifiedSync()) ? a : b
      );

      final content = await latestLogFile.readAsString();
      final lines = content.split('\n').where((line) => line.isNotEmpty).toList();
      final recentLines = lines.length > 100 ? lines.sublist(lines.length - 100) : lines;

      if (!mounted) return;
      
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.bug_report),
              const SizedBox(width: 8),
              Expanded(child: Text('Debug Logs (Last 100 lines)', style: const TextStyle(fontSize: 16))),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: SingleChildScrollView(
              child: Text(
                recentLines.join('\n'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 10),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _showSnackBar('Error reading logs: $e', Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final discoveredUsers = _networkService.discoveredUsers;

    return Scaffold(
      appBar: AppBar(
        title: Text('${l10n.discoverUsers} (${discoveredUsers.length})'),
        actions: [
          if (_isSearching)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else ...[
            IconButton(
              onPressed: _showLogsDialog,
              icon: const Icon(Icons.bug_report),
              tooltip: 'View Debug Logs',
            ),
            IconButton(
              onPressed: _intensiveScan,
              icon: const Icon(Icons.radar),
              tooltip: 'Intensive VPN Scan',
            ),
            IconButton(
              onPressed: _startDiscovery,
              icon: const Icon(Icons.refresh),
              tooltip: l10n.refresh,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          // Network Info Card
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isSearching ? Icons.search : Icons.wifi,
                        color: Theme.of(context).primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Network Status',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('Your IP: '),
                      Text(
                        _networkService.localIpAddress ?? 'Unknown',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _networkService.localIpAddress?.startsWith('26.') == true 
                            ? Colors.green 
                            : Colors.orange,
                        ),
                      ),
                      if (_networkService.localIpAddress?.startsWith('26.') == true)
                        const Text(' ✓ Radmin VPN', style: TextStyle(color: Colors.green, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isSearching 
                      ? '🔍 Intensive scanning in progress...' 
                      : discoveredUsers.isEmpty
                          ? 'No users found. Check logs for diagnostics.'
                          : 'Found ${discoveredUsers.length} users • Auto-refresh active',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Troubleshoot: Disable Windows Firewall • Check Radmin VPN • View logs folder',
                    style: TextStyle(fontSize: 10, color: Colors.grey[500], fontStyle: FontStyle.italic),
                  ),
                  if (_networkService.localIpAddress?.startsWith('26.') != true)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        '⚠️ Connect to Radmin VPN for better discovery',
                        style: TextStyle(fontSize: 12, color: Colors.orange),
                      ),
                    ),
                ],
              ),
            ),
          ),
          
          // Users list
          Expanded(
            child: discoveredUsers.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _isSearching 
                          ? l10n.searchingForUsers
                          : l10n.noUsersFound,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                      if (!_isSearching) ...[
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _startDiscovery,
                          icon: const Icon(Icons.search),
                          label: Text(l10n.discoverUsers),
                        ),
                      ],
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: discoveredUsers.length,
                  itemBuilder: (context, index) {
                    final user = discoveredUsers.values.elementAt(index);
                    final userCode = _generateCodeForUser(user);
                    
                    return Card(
                      child: ListTile(
                        leading: UserAvatar(
                          name: user.displayName,
                          size: 40,
                        ),
                        title: Text(user.displayName),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${user.ipAddress}:${user.port}'),
                            Text(
                              'Code: ${user.displayName}#$userCode',
                              style: TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: Theme.of(context).primaryColor,
                              ),
                            ),
                          ],
                        ),
                        trailing: Consumer<UserProvider>(
                          builder: (context, userProvider, child) {
                            final isAlreadyContact = userProvider.contacts
                              .any((contact) => contact.id == user.id);
                            
                            if (isAlreadyContact) {
                              return const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              );
                            }
                            
                            return IconButton(
                              onPressed: () => _addContact(user.id),
                              icon: const Icon(Icons.person_add),
                              tooltip: l10n.addContact,
                            );
                          },
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
