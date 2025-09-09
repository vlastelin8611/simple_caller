import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/providers/app_state_provider.dart';
import 'package:ytalk/l10n/app_localizations.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  bool _showQRScanner = false;

  @override
  void dispose() {
    _nameController.dispose();
    _qrController?.dispose();
    super.dispose();
  }

  void _createUser() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showErrorSnackBar(AppLocalizations.of(context)!.enterYourName);
      return;
    }

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final appState = Provider.of<AppStateProvider>(context, listen: false);
    
    appState.showLoading();
    await userProvider.createUser(name);
    appState.hideLoading();

    if (userProvider.errorMessage != null) {
      _showErrorSnackBar(userProvider.errorMessage!);
      userProvider.clearError();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer2<UserProvider, AppStateProvider>(
        builder: (context, userProvider, appState, child) {
          if (_showQRScanner) {
            return _buildQRScanner();
          }

          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Theme.of(context).primaryColor.withOpacity(0.1),
                  Theme.of(context).colorScheme.background,
                ],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo and title
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 100,
                      color: Colors.blue,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Welcome to YTalk',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Local network messenger',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 48),

                    // Name input
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.setupProfile,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _nameController,
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(context)!.yourName,
                                hintText: AppLocalizations.of(context)!.enterDisplayName,
                                prefixIcon: const Icon(Icons.person_outline),
                              ),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _createUser(),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Action buttons
                    ElevatedButton.icon(
                      onPressed: appState.isLoading ? null : _createUser,
                      icon: appState.isLoading 
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward),
                      label: Text(appState.isLoading ? AppLocalizations.of(context)!.creatingProfile : AppLocalizations.of(context)!.getStarted),
                    ),

                    const SizedBox(height: 16),
                    
                    const Divider(),
                    
                    const SizedBox(height: 16),

                    // QR Code features
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _showQRDialog,
                            icon: const Icon(Icons.qr_code),
                            label: Text(AppLocalizations.of(context)!.myQR),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => _showQRScanner = true),
                            icon: const Icon(Icons.qr_code_scanner),
                            label: Text(AppLocalizations.of(context)!.scanQR),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),

                    // Information card
                    Card(
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Theme.of(context).primaryColor,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'YTalk works in your local network or VPN. No internet required!',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).primaryColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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

  void _showQRDialog() {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final qrData = userProvider.getQRCodeData();
    
    if (qrData.isEmpty) {
      _showErrorSnackBar('Please create your profile first');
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
                  'Your QR Code',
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
                Text(
                  'Share this QR code with others to add you as a contact',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
