import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class DownloadNotifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _channel = 'zunely_downloads';
  static const _id = 4107;
  static bool _ready = false;
  static bool _foreground = false;
  static int _lastPercent = -1;
  static DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    if (_ready) return;
    await _plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('ic_stat_download')));
    await _android?.createNotificationChannel(const AndroidNotificationChannel(
      _channel,
      'Downloads',
      description: 'Progress of songs you download',
      importance: Importance.low,
      showBadge: false,
      playSound: false,
      enableVibration: false,
    ));
    _ready = true;
  }

  static Future<void> allow() async {
    await init();
    try {
      await _android?.requestNotificationsPermission();
    } catch (_) {}
  }

  static AndroidNotificationDetails _details({int? percent, bool ongoing = true, bool indeterminate = false}) =>
      AndroidNotificationDetails(
        _channel,
        'Downloads',
        channelDescription: 'Progress of songs you download',
        importance: Importance.low,
        priority: Priority.low,
        icon: 'ic_stat_download',
        onlyAlertOnce: true,
        ongoing: ongoing,
        autoCancel: !ongoing,
        playSound: false,
        enableVibration: false,
        category: AndroidNotificationCategory.progress,
        showProgress: ongoing,
        maxProgress: 100,
        progress: percent ?? 0,
        indeterminate: indeterminate,
      );

  static Future<void> progress({required String title, required String body, required double fraction}) async {
    await init();
    final percent = (fraction * 100).clamp(0, 100).round();
    final now = DateTime.now();
    if (_foreground && percent == _lastPercent && now.difference(_lastAt).inMilliseconds < 1500) return;
    if (_foreground && now.difference(_lastAt).inMilliseconds < 700 && percent - _lastPercent < 3 && percent != 100) return;
    _lastPercent = percent;
    _lastAt = now;
    final details = NotificationDetails(android: _details(percent: percent));
    try {
      if (!_foreground) {
        await _android?.startForegroundService(
          _id,
          title,
          body,
          notificationDetails: _details(percent: percent),
          foregroundServiceTypes: {AndroidServiceForegroundType.foregroundServiceTypeDataSync},
        );
        _foreground = true;
      } else {
        await _plugin.show(_id, title, body, details);
      }
    } catch (_) {}
  }

  static Future<void> waiting(String body) async {
    await init();
    await _stopService();
    try {
      await _plugin.show(_id, 'Downloads paused', body, NotificationDetails(android: _details(ongoing: false)));
    } catch (_) {}
  }

  static Future<void> _stopService() async {
    if (!_foreground) return;
    _foreground = false;
    _lastPercent = -1;
    try {
      await _android?.stopForegroundService();
    } catch (_) {}
  }

  static Future<void> finish({required int done, required int failed}) async {
    await init();
    await _stopService();
    final title = failed == 0 ? 'Downloads complete' : 'Downloads finished';
    final body = failed == 0
        ? '$done ${done == 1 ? 'song' : 'songs'} saved to your phone'
        : '$done saved, $failed could not be downloaded';
    try {
      await _plugin.show(_id, title, body, NotificationDetails(android: _details(ongoing: false)));
    } catch (_) {}
  }

  static Future<void> cancel() async {
    await _stopService();
    try {
      await _plugin.cancel(_id);
    } catch (_) {}
  }
}
