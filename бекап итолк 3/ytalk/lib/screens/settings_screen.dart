import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/providers/app_state_provider.dart';
import 'package:ytalk/providers/language_provider.dart';
import 'package:ytalk/providers/chat_provider.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/database_service.dart';
import 'package:ytalk/widgets/user_avatar.dart';
import 'package:ytalk/l10n/app_localizations.dart';
import 'package:ytalk/screens/discovered_users_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  bool _isEditingName = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _refreshNetworkInfo();
  }

  void _refreshNetworkInfo() async {
    // Force refresh IP address when settings screen opens
    await NetworkService().refreshIpAddress();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _loadUserData() {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    if (userProvider.currentUser != null) {
      _nameController.text = userProvider.currentUser!.displayName;
    }
  }

  void _showQRDialog() {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final qrData = userProvider.getQRCodeData();
    final textCode = userProvider.getShareableCode();
    final l10n = AppLocalizations.of(context)!;
    
    if (qrData.isEmpty) {
      _showErrorSnackBar(l10n.qrNotAvailable);
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.yourQRCode,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: QrImageView(
                    data: qrData,
                    version: QrVersions.auto,
                    size: 200.0,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Your Text Code:',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        textCode,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Share this code with others to add you as a contact',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.close),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _showAddContactDialog();
                      },
                      icon: const Icon(Icons.person_add),
                      label: Text(l10n.addContact),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _updateUserName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty || newName.length < 2) {
      _showErrorSnackBar(AppLocalizations.of(context)!.nameMinLength);
      return;
    }

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    await userProvider.updateUser(displayName: newName);
    
    setState(() {
      _isEditingName = false;
    });

    if (userProvider.errorMessage != null) {
      _showErrorSnackBar(userProvider.errorMessage!);
      userProvider.clearError();
    } else {
      _showSuccessSnackBar(AppLocalizations.of(context)!.nameUpdated);
    }
  }

  void _clearAllData() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.clearAllData),
          content: Text(l10n.confirmClearData),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await DatabaseService().clearAllData();
                _showSuccessSnackBar(l10n.allDataCleared);
              },
              child: Text(l10n.delete, style: const TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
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



  void _showAddContactDialog() {
    final l10n = AppLocalizations.of(context)!;
    _codeController.clear();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.addContact),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.enterContactCode,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _codeController,
                decoration: InputDecoration(
                  labelText: 'Name#123456 or 123456',
                  hintText: 'John#123456',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.tag),
                ),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addContactByCode(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(context);
                        await NetworkService().discoverUsers();
                        _showSuccessSnackBar(l10n.searchingForUsers);
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.discoverUsers),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            ElevatedButton(
              onPressed: _addContactByCode,
              child: Text(l10n.addByCode),
            ),
          ],
        );
      },
    );
  }

  void _addContactByCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;

    Navigator.pop(context);

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final success = await userProvider.addContactFromTextCode(code);

    if (success) {
      _showSuccessSnackBar(AppLocalizations.of(context)!.contactAdded);
    } else {
      _showErrorSnackBar(userProvider.errorMessage ?? 'Failed to add contact');
      userProvider.clearError();
    }
  }

  void _showLanguageDialog() {
    final l10n = AppLocalizations.of(context)!;
    final languageProvider = Provider.of<LanguageProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.languageSelection),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: LanguageProvider.supportedLocales.map((locale) {
              final isSelected = languageProvider.currentLocale.languageCode == locale.languageCode;
              return ListTile(
                leading: Radio<String>(
                  value: locale.languageCode,
                  groupValue: languageProvider.currentLocale.languageCode,
                  onChanged: (value) {
                    if (value != null) {
                      languageProvider.changeLanguage(value);
                      Navigator.pop(context);
                    }
                  },
                ),
                title: Text(languageProvider.getLanguageName(locale.languageCode)),
                onTap: () {
                  languageProvider.changeLanguage(locale.languageCode);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
          ],
        );
      },
    );
  }

  void _logoutUser() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.logout),
          content: Text(l10n.confirmLogout),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final userProvider = Provider.of<UserProvider>(context, listen: false);
                await userProvider.logoutUser();
                
                if (mounted) {
                  // Navigate back to welcome screen
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/', 
                    (route) => false,
                  );
                }
              },
              child: Text(l10n.logout, style: const TextStyle(color: Colors.orange)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        elevation: 0,
      ),
      body: Consumer<UserProvider>(
        builder: (context, userProvider, child) {
          final user = userProvider.currentUser;
          
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Section
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Avatar and basic info
                        Row(
                          children: [
                            UserAvatar(
                              name: user?.displayName ?? '',
                              size: 60,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_isEditingName)
                                    TextField(
                                      controller: _nameController,
                                      decoration: const InputDecoration(
                                        labelText: 'Display Name',
                                        border: OutlineInputBorder(),
                                      ),
                                      onSubmitted: (_) => _updateUserName(),
                                    )
                                  else
                                    Text(
                                      user?.displayName ?? 'Unknown User',
                                      style: Theme.of(context).textTheme.titleLarge,
                                    ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'ID: ${user?.id ?? 'N/A'}',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 12,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_isEditingName)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () {
                                      _loadUserData();
                                      setState(() => _isEditingName = false);
                                    },
                                    icon: const Icon(Icons.close),
                                  ),
                                  IconButton(
                                    onPressed: _updateUserName,
                                    icon: const Icon(Icons.check, color: Colors.green),
                                  ),
                                ],
                              )
                            else
                              IconButton(
                                onPressed: () => setState(() => _isEditingName = true),
                                icon: const Icon(Icons.edit),
                              ),
                          ],
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // QR Code button
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _showQRDialog,
                                icon: const Icon(Icons.qr_code),
                                label: Text(AppLocalizations.of(context)!.shareYourCode),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _showAddContactDialog,
                                icon: const Icon(Icons.person_add),
                                label: Text(AppLocalizations.of(context)!.addContact),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Network Section
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Network',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.wifi),
                        title: const Text('Current IP Address'),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              NetworkService().localIpAddress ?? 'Not detected',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: NetworkService().localIpAddress?.startsWith('127.') == true 
                                  ? Colors.red 
                                  : Colors.green,
                              ),
                            ),
                            Text(
                              'Priority: VPN > Other > Local networks',
                              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                        trailing: IconButton(
                          onPressed: () async {
                            await NetworkService().refreshIpAddress();
                            setState(() {});
                            _showSuccessSnackBar('IP address refreshed');
                          },
                          icon: const Icon(Icons.refresh),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.search),
                        title: Text(AppLocalizations.of(context)!.discoverUsers),
                        subtitle: const Text('Search for users in local network'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const DiscoveredUsersScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Statistics Section
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Statistics',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.contacts),
                        title: const Text('Contacts'),
                        trailing: Text('${userProvider.contacts.length}'),
                      ),
                      Consumer<ChatProvider>(
                        builder: (context, chatProvider, child) {
                          return ListTile(
                            leading: const Icon(Icons.chat),
                            title: const Text('Chats'),
                            trailing: Text('${chatProvider.chats.length}'),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Appearance Section
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Appearance',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.palette),
                        title: const Text('Theme'),
                        subtitle: const Text('Follow system'),
                        trailing: const Icon(Icons.brightness_auto),
                      ),
                      Consumer<LanguageProvider>(
                        builder: (context, languageProvider, child) {
                          final l10n = AppLocalizations.of(context)!;
                          return ListTile(
                            leading: const Icon(Icons.language),
                            title: Text(l10n.language),
                            subtitle: Text(languageProvider.getLanguageName(
                              languageProvider.currentLocale.languageCode,
                            )),
                            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                            onTap: _showLanguageDialog,
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Advanced Section
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Advanced',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.logout, color: Colors.orange),
                        title: Text(AppLocalizations.of(context)!.logout, style: const TextStyle(color: Colors.orange)),
                        subtitle: Text(AppLocalizations.of(context)!.exitProfile),
                        onTap: _logoutUser,
                      ),
                      ListTile(
                        leading: const Icon(Icons.delete_forever, color: Colors.red),
                        title: Text(AppLocalizations.of(context)!.clearAllData, style: const TextStyle(color: Colors.red)),
                        subtitle: Text(AppLocalizations.of(context)!.deleteAllMessages),
                        onTap: _clearAllData,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // About Section
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'About',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.info),
                        title: const Text('Version'),
                        subtitle: const Text('1.0.0 (Beta)'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.code),
                        title: const Text('Open Source'),
                        subtitle: const Text('Built with Flutter & WebRTC'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),
              ],
            ),
          );
        },
      ),
    );
  }
}
