import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/services/database_service.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/logger_service.dart';
import 'dart:convert';

class UserProvider extends ChangeNotifier {
  User? _currentUser;
  List<User> _contacts = [];
  bool _isLoading = false;
  String? _errorMessage;

  User? get currentUser => _currentUser;
  List<User> get contacts => _contacts;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  final DatabaseService _databaseService = DatabaseService();
  final NetworkService _networkService = NetworkService();

  // Load user data from local storage
  Future<void> loadUserData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString('current_user');
      
      if (userJson != null) {
        final userMap = json.decode(userJson);
        _currentUser = User.fromJson(userMap);
        
        // CRITICAL: Set current user in NetworkService for auto-discovery response
        await _networkService.setCurrentUser(_currentUser!);
        await logger.info('UserProvider', '🚀 User set in NetworkService for broadcasts');
        
        // Update last seen
        await updateLastSeen();
        
        // Load contacts
        await loadContacts();
      }
    } catch (e) {
      _errorMessage = 'Failed to load user data: $e';
      debugPrint('Error loading user data: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Create new user
  Future<void> createUser(String displayName) async {
    _isLoading = true;
    notifyListeners();

    try {
      final user = User.create(displayName: displayName);
      await saveUser(user);
      _currentUser = user;
      
      // Set current user in NetworkService for auto-discovery response  
      _networkService.setCurrentUser(user);
      
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Failed to create user: $e';
      debugPrint('Error creating user: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Update user profile
  Future<void> updateUser({
    String? displayName,
    String? ipAddress,
    int? port,
    bool? isOnline,
  }) async {
    if (_currentUser == null) return;

    try {
      await logger.info('UserProvider', 'Updating user: ID=${_currentUser!.id}, displayName=${displayName ?? _currentUser!.displayName}');
      
      final oldDisplayName = _currentUser!.displayName;
      
      _currentUser = _currentUser!.copyWith(
        displayName: displayName,
        ipAddress: ipAddress,
        port: port,
        isOnline: isOnline,
        lastSeen: DateTime.now(),
      );
      
      // Update current user in NetworkService to announce changes on network
      await _networkService.setCurrentUser(_currentUser!);
      await logger.info('UserProvider', '🚀 Updated user in NetworkService');
      
      // If display name changed, announce presence immediately to update other users
      if (displayName != null && displayName != oldDisplayName) {
        await logger.info('UserProvider', 'Display name changed from "$oldDisplayName" to "$displayName", announcing presence');
        await _networkService.announcePresence(_currentUser!);
      }
      
      await saveUser(_currentUser!);
      notifyListeners();
      
      await logger.info('UserProvider', 'User update completed successfully');
    } catch (e) {
      _errorMessage = 'Failed to update user: $e';
      debugPrint('Error updating user: $e');
      await logger.error('UserProvider', 'Failed to update user: $e');
      notifyListeners();
    }
  }

  // Save user to local storage
  Future<void> saveUser(User user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = json.encode(user.toJson());
      await prefs.setString('current_user', userJson);
      
      // Mark user as logged in
      await prefs.setBool('user_logged_in', true);
      
      // Also save to database
      await _databaseService.insertUser(user);
    } catch (e) {
      throw Exception('Failed to save user: $e');
    }
  }

  // Logout user (clear profile)
  Future<void> logoutUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('current_user');
      await prefs.setBool('user_logged_in', false);
      
      _currentUser = null;
      _contacts.clear();
      
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to logout: $e';
      debugPrint('Error during logout: $e');
      notifyListeners();
    }
  }

  // Check if user is logged in
  Future<bool> isUserLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('user_logged_in') ?? false;
      final userJson = prefs.getString('current_user');
      return isLoggedIn && userJson != null;
    } catch (e) {
      return false;
    }
  }

  // Update last seen timestamp
  Future<void> updateLastSeen() async {
    if (_currentUser != null) {
      await updateUser(isOnline: true);
    }
  }

  // Set user offline
  Future<void> setOffline() async {
    if (_currentUser != null) {
      await updateUser(isOnline: false);
    }
  }

  // Load contacts from database
  Future<void> loadContacts() async {
    try {
      _contacts = await _databaseService.getAllContacts();
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading contacts: $e');
    }
  }

  // Add contact
  Future<void> addContact(User contact) async {
    try {
      if (!_contacts.any((c) => c.id == contact.id)) {
        await _databaseService.insertUser(contact);
        _contacts.add(contact);
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = 'Failed to add contact: $e';
      debugPrint('Error adding contact: $e');
      notifyListeners();
    }
  }

  // Update contact status
  Future<void> updateContactStatus(String userId, {bool? isOnline, String? ipAddress, int? port}) async {
    try {
      final contactIndex = _contacts.indexWhere((c) => c.id == userId);
      if (contactIndex != -1) {
        _contacts[contactIndex] = _contacts[contactIndex].copyWith(
          isOnline: isOnline,
          ipAddress: ipAddress,
          port: port,
          lastSeen: DateTime.now(),
        );
        
        await _databaseService.insertUser(_contacts[contactIndex]);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error updating contact status: $e');
    }
  }

  // Find contact by ID
  User? getContactById(String id) {
    try {
      return _contacts.firstWhere((contact) => contact.id == id);
    } catch (e) {
      return null;
    }
  }

  // Remove contact
  Future<void> removeContact(String userId) async {
    try {
      _contacts.removeWhere((contact) => contact.id == userId);
      // Note: We might want to keep the user in database but mark as not-contact
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to remove contact: $e';
      debugPrint('Error removing contact: $e');
      notifyListeners();
    }
  }

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Generate QR code data for current user
  String getQRCodeData() {
    if (_currentUser == null) return '';
    
    return json.encode({
      'id': _currentUser!.id,
      'name': _currentUser!.displayName,
      'type': 'ytalk_contact',
    });
  }

  // Generate text code for current user (6-character code)
  String getTextCode() {
    if (_currentUser == null) return '';
    
    // Create a unique 6-character code from user ID
    final hash = _currentUser!.id.hashCode.abs();
    final code = (hash % 999999).toString().padLeft(6, '0');
    return code;
  }

  // Generate shareable text with both name and code
  String getShareableCode() {
    if (_currentUser == null) return '';
    
    return '${_currentUser!.displayName}#${getTextCode()}';
  }

  // Parse QR code data and add as contact
  Future<bool> addContactFromQRCode(String qrData) async {
    try {
      final data = json.decode(qrData);
      
      if (data['type'] != 'ytalk_contact') {
        _errorMessage = 'Invalid QR code';
        notifyListeners();
        return false;
      }
      
      final contact = User.create(
        displayName: data['name'],
        customId: data['id'],
      );
      
      await addContact(contact);
      return true;
    } catch (e) {
      _errorMessage = 'Failed to add contact from QR code: $e';
      debugPrint('Error parsing QR code: $e');
      notifyListeners();
      return false;
    }
  }

  // Add contact by text code (format: "Name#123456" or just "123456")
  Future<bool> addContactFromTextCode(String textCode) async {
    try {
      textCode = textCode.trim();
      
      String? targetName;
      String? targetCode;
      
      // Check if format is "Name#123456"
      if (textCode.contains('#')) {
        final parts = textCode.split('#');
        if (parts.length != 2) {
          _errorMessage = 'Invalid code format. Use: Name#123456';
          notifyListeners();
          return false;
        }
        targetName = parts[0].trim();
        targetCode = parts[1].trim();
      } else {
        // Just code "123456"
        targetCode = textCode;
      }
      
      // Validate code format (6 digits)
      if (targetCode == null || !RegExp(r'^\d{6}$').hasMatch(targetCode)) {
        _errorMessage = 'Code must be 6 digits';
        notifyListeners();
        return false;
      }
      
      // Check if it's not our own code
      if (targetCode == getTextCode()) {
        _errorMessage = 'Cannot add yourself as contact';
        notifyListeners();
        return false;
      }
      
      // Try to find this user in discovered users first
      User? foundUser;
      try {
        foundUser = _networkService.discoveredUsers.values.firstWhere(
          (user) => _generateCodeForUser(user) == targetCode,
        );
        debugPrint('Found user in discovered list: ${foundUser.displayName}');
      } catch (e) {
        debugPrint('User not found in discovered users, will trigger network discovery');
      }
      
      // If not found in discovered users, trigger discovery and wait
      if (foundUser == null) {
        debugPrint('Triggering network discovery to find user with code: $targetCode');
        await _networkService.discoverUsers();
        
        // Wait a moment for responses
        await Future.delayed(Duration(seconds: 2));
        
        // Try again
        try {
          foundUser = _networkService.discoveredUsers.values.firstWhere(
            (user) => _generateCodeForUser(user) == targetCode,
          );
          debugPrint('Found user after discovery: ${foundUser.displayName}');
        } catch (e) {
          // Still not found, create placeholder contact with the name if provided
          if (targetName != null && targetName.isNotEmpty) {
            // Use the code as part of ID to ensure consistency
            final userId = 'placeholder_$targetCode';
            foundUser = User.create(
              displayName: targetName,
              customId: userId,
            );
            debugPrint('Created placeholder contact: $targetName');
          } else {
            _errorMessage = 'User not found in network. Try discovery first or provide full format "Name#$targetCode"';
            notifyListeners();
            return false;
          }
        }
      }
      
      await logger.info('UserProvider', 'Attempting to add contact: ${foundUser.displayName} (ID: ${foundUser.id}, code: $targetCode)');
      
      // Check if contact already exists BY ID ONLY (not by code, because user might have changed name)
      final existingContact = _contacts.firstWhere(
        (contact) => contact.id == foundUser!.id, 
        orElse: () => User.create(displayName: ''), // dummy user
      );
      
      if (existingContact.displayName.isNotEmpty) {
        await logger.warning('UserProvider', 'Contact already exists: ${existingContact.displayName} (ID: ${existingContact.id})');
        // Update existing contact with new information instead of rejecting
        final contactIndex = _contacts.indexWhere((contact) => contact.id == foundUser!.id);
        if (contactIndex != -1) {
          _contacts[contactIndex] = foundUser!;
          await _databaseService.insertUser(foundUser!);
          await logger.info('UserProvider', 'Updated existing contact: ${foundUser!.displayName}');
          notifyListeners();
          return true;
        }
        
        _errorMessage = 'Contact already exists: ${existingContact.displayName}';
        notifyListeners();
        return false;
      }
      
      await addContact(foundUser!);
      debugPrint('Successfully added contact: ${foundUser.displayName}');
      return true;
      
    } catch (e) {
      _errorMessage = 'Failed to add contact: $e';
      debugPrint('Error adding contact from text code: $e');
      notifyListeners();
      return false;
    }
  }
  
  // Generate code for any user (helper method)
  String _generateCodeForUser(User user) {
    final hash = user.id.hashCode.abs();
    return (hash % 999999).toString().padLeft(6, '0');
  }
}
