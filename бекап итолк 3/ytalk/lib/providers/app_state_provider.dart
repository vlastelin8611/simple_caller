import 'package:flutter/material.dart';

enum AppState {
  initializing,
  welcome,
  chatList,
  chat,
  call,
  settings,
}

class AppStateProvider extends ChangeNotifier {
  AppState _currentState = AppState.initializing;
  bool _isLoading = false;
  String? _errorMessage;

  AppState get currentState => _currentState;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void setState(AppState newState) {
    if (_currentState != newState) {
      _currentState = newState;
      notifyListeners();
    }
  }

  void setLoading(bool loading) {
    if (_isLoading != loading) {
      _isLoading = loading;
      notifyListeners();
    }
  }

  void setError(String? error) {
    if (_errorMessage != error) {
      _errorMessage = error;
      notifyListeners();
    }
  }

  void clearError() {
    setError(null);
  }

  // Navigation helpers
  void navigateToWelcome() => setState(AppState.welcome);
  void navigateToChatList() => setState(AppState.chatList);
  void navigateToChat() => setState(AppState.chat);
  void navigateToCall() => setState(AppState.call);
  void navigateToSettings() => setState(AppState.settings);

  // Show loading with optional message
  void showLoading() => setLoading(true);
  void hideLoading() => setLoading(false);

  // Show error dialog
  void showError(String message) {
    setError(message);
    hideLoading();
  }
}
