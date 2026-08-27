import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class EmergencyAlarmService {
  static final EmergencyAlarmService _instance = EmergencyAlarmService._internal();
  factory EmergencyAlarmService() => _instance;
  EmergencyAlarmService._internal();

  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;

  bool get isPlaying => _isPlaying;

  Future<void> startAlarm() async {
    if (_isPlaying) return;

    try {
      // Set to loop mode
      await _player.setReleaseMode(ReleaseMode.loop);
      
      // Do NOT force volume. Let system decide.
      // Use 'notification' content type so it respects the ringer switch (Silent Mode).
      final AudioContext audioContext = AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
        ),
        android: AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: true,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.notification, // Respects ringer
          audioFocus: AndroidAudioFocus.gain,
        ),
      );
      await _player.setAudioContext(audioContext);
      
      // Play from local asset for reliability
      await _player.play(AssetSource('audio/alarm.mp3')); 
      
      _isPlaying = true;
      if (kDebugMode) {
        print('Emergency alarm started');
      }
    } catch (e) {
      print('Error playing alarm: $e');
    }
  }

  Future<void> stopAlarm() async {
    if (!_isPlaying) return;

    try {
      await _player.stop();
      _isPlaying = false;
      if (kDebugMode) {
        print('Emergency alarm stopped');
      }
    } catch (e) {
      print('Error stopping alarm: $e');
    }
  }
}
