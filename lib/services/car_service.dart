import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'player_service.dart';
import 'settings_service.dart';

class CarService {
  static StreamSubscription<AudioDevicesChangedEvent>? _sub;
  static Timer? _pending;

  static bool _isCarOrBluetooth(AudioDevice d) =>
      d.isOutput &&
      (d.type == AudioDeviceType.bluetoothA2dp || d.type == AudioDeviceType.bluetoothSco || d.type == AudioDeviceType.usbAudio);

  static Future<void> start() async {
    if (_sub != null) return;
    final session = await AudioSession.instance;
    _sub = session.devicesChangedStream.listen((e) {
      final ps = PlayerService.i;
      if (e.devicesAdded.any(_isCarOrBluetooth) && SettingsService.i.carAutoPlay) {
        _pending?.cancel();
        _pending = Timer(const Duration(milliseconds: 2200), () async {
          if (ps.player.playing) return;
          if (ps.queue.isEmpty) await ps.restore();
          if (ps.queue.isNotEmpty) ps.player.play();
        });
      }
      if (e.devicesRemoved.any(_isCarOrBluetooth) && SettingsService.i.carAutoPause) {
        _pending?.cancel();
        if (ps.player.playing) ps.player.pause();
      }
    });
  }

  static void stop() {
    _pending?.cancel();
    _sub?.cancel();
    _sub = null;
  }
}
