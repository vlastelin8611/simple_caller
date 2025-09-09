import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';

enum NotificationSound {
  message,
  incomingCall,
  outgoingCall,
  callEnd,
  userOnline,
  userOffline,
  messageSent,
  error,
}

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _soundsEnabled = true;
  double _volume = 0.7;

  bool get soundsEnabled => _soundsEnabled;
  double get volume => _volume;

  Future<void> initialize() async {
    try {
      // Load sound settings from preferences if needed
      await _audioPlayer.setVolume(_volume);
      debugPrint('AudioService initialized');
    } catch (e) {
      debugPrint('Error initializing AudioService: $e');
    }
  }

  Future<void> playNotificationSound(NotificationSound sound) async {
    if (!_soundsEnabled) return;

    try {
      final soundPath = _getSoundPath(sound);
      if (soundPath != null) {
        await _audioPlayer.play(AssetSource(soundPath));
      } else {
        // Fallback to system sound
        await _playSystemSound(sound);
      }
    } catch (e) {
      debugPrint('Error playing notification sound: $e');
      // Fallback to system sound
      await _playSystemSound(sound);
    }
  }

  String? _getSoundPath(NotificationSound sound) {
    switch (sound) {
      case NotificationSound.message:
        return 'sounds/message.wav';
      case NotificationSound.incomingCall:
        return 'sounds/incoming_call.wav';
      case NotificationSound.outgoingCall:
        return 'sounds/outgoing_call.wav';
      case NotificationSound.callEnd:
        return 'sounds/call_end.wav';
      case NotificationSound.userOnline:
        return 'sounds/user_online.wav';
      case NotificationSound.userOffline:
        return 'sounds/user_offline.wav';
      case NotificationSound.messageSent:
        return 'sounds/message_sent.wav';
      case NotificationSound.error:
        return 'sounds/error.wav';
      default:
        return null;
    }
  }

  Future<void> _playSystemSound(NotificationSound sound) async {
    // Generate different pitched tones for different notifications
    try {
      switch (sound) {
        case NotificationSound.message:
          await _playTone(800, 200); // High tone, short
          break;
        case NotificationSound.incomingCall:
          await _playCallRingtone();
          break;
        case NotificationSound.outgoingCall:
          await _playTone(400, 500); // Lower tone, longer
          break;
        case NotificationSound.callEnd:
          await _playTone(300, 300);
          break;
        case NotificationSound.userOnline:
          await _playTone(600, 150);
          await Future.delayed(const Duration(milliseconds: 100));
          await _playTone(800, 150);
          break;
        case NotificationSound.userOffline:
          await _playTone(600, 150);
          await Future.delayed(const Duration(milliseconds: 100));
          await _playTone(400, 150);
          break;
        case NotificationSound.messageSent:
          await _playTone(1000, 100); // Very high, very short
          break;
        case NotificationSound.error:
          await _playTone(200, 400); // Low tone, medium length
          break;
      }
    } catch (e) {
      debugPrint('Error playing system sound: $e');
    }
  }

  Future<void> _playTone(int frequency, int duration) async {
    // Play a beep sound as fallback when sound files are not available
    try {
      await _audioPlayer.play(AssetSource('sounds/call_end.mp3'));
      await Future.delayed(Duration(milliseconds: duration));
      await _audioPlayer.stop();
    } catch (e) {
      debugPrint('Error playing tone: $e - frequency: ${frequency}Hz, duration: ${duration}ms');
    }
  }

  Future<void> _playCallRingtone() async {
    // Play a ringtone pattern
    for (int i = 0; i < 3; i++) {
      await _playTone(800, 300);
      await Future.delayed(const Duration(milliseconds: 200));
      await _playTone(600, 300);
      await Future.delayed(const Duration(milliseconds: 800));
      if (!_soundsEnabled) break;
    }
  }

  Future<void> setSoundsEnabled(bool enabled) async {
    _soundsEnabled = enabled;
    debugPrint('Sounds ${enabled ? 'enabled' : 'disabled'}');
  }

  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0);
    await _audioPlayer.setVolume(_volume);
    debugPrint('Volume set to: $_volume');
  }

  Future<void> stopAllSounds() async {
    try {
      await _audioPlayer.stop();
    } catch (e) {
      debugPrint('Error stopping sounds: $e');
    }
  }

  void dispose() {
    _audioPlayer.dispose();
  }
}
