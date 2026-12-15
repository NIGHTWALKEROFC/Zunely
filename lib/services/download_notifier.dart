import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class DownloadNotifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _channel = 'zunely_downloads';
  static const _id = 4107;
  static bool _ready = false;
  static bool _foreground = false;
  static bool _serviceFailed = false;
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

  static AndroidNotificationDetails _details({
    int percent = 0,
    bool ongoing = true,
    bool indeterminate = false,
    StyleInformation? style,
  }) =>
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
        category: ongoing ? AndroidNotificationCategory.progress : AndroidNotificationCategory.status,
        showProgress: ongoing,
        maxProgress: 100,
        progress: percent,
        indeterminate: indeterminate,
        styleInformation: style,
      );

  static Future<void> progress({
    required String title,
    required String body,
    required double fraction,
    bool indeterminate = false,
    bool force = false,
  }) async {
    await init();
    final now = DateTime.now();
    if (!force && now.difference(_lastAt) < const Duration(milliseconds: 450)) return;
    _lastAt = now;
    final percent = (fraction * 100).clamp(0, 100).round();
    final details = _details(percent: percent, indeterminate: indeterminate);
    if (!_foreground && !_serviceFailed) {
      try {
        await _android?.startForegroundService(
          _id,
          title,
          body,
          notificationDetails: details,
          foregroundServiceTypes: {AndroidServiceForegroundType.foregroundServiceTypeDataSync},
        );
        _foreground = true;
        return;
      } catch (_) {
        _serviceFailed = true;
      }
    }
    try {
      await _plugin.show(_id, title, body, NotificationDetails(android: details));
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
    try {
      await _android?.stopForegroundService();
    } catch (_) {}
  }

  static Future<void> finish({required List<String> titles, required int failed}) async {
    await init();
    await _stopService();
    final done = titles.length;
    final String title;
    final String body;
    if (done == 1 && failed == 0) {
      title = 'Downloaded';
      body = titles.first;
    } else {
      title = done == 0 ? 'Download failed' : '$done songs downloaded';
      final shown = titles.take(3).join('  ·  ');
      final extra = done > 3 ? '  +${done - 3} more' : '';
      body = failed == 0 ? '$shown$extra' : '$shown$extra  ($failed failed)';
    }
    final lines = titles.take(6).toList();
    final style = done > 1
        ? InboxStyleInformation(lines, contentTitle: title, summaryText: 'Available offline in Zunely')
        : BigTextStyleInformation(done == 1 ? '${titles.first}\nAvailable offline in Zunely' : body, contentTitle: title);
    try {
      await _plugin.show(_id, title, body, NotificationDetails(android: _details(ongoing: false, style: style)));
    } catch (_) {}
  }

  static Future<void> cancel() async {
    await _stopService();
    try {
      await _plugin.cancel(_id);
    } catch (_) {}
  }
}
