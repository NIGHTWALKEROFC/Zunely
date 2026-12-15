import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ConnectivityService extends ChangeNotifier {
  ConnectivityService._();
  static final i = ConnectivityService._();

  static const _probes = [
    'https://connectivitycheck.gstatic.com/generate_204',
    'https://www.google.com/generate_204',
    'https://cp.cloudflare.com/generate_204',
  ];

  bool online = true;
  bool wifi = true;
  bool _link = true;
  int _fails = 0;
  DateTime _lastOk = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _timer;
  bool _probing = false;

  Future<void> start() async {
    final p = await SharedPreferences.getInstance();
    online = p.getBool('last_online') ?? true;
    _apply(await Connectivity().checkConnectivity());
    _sub = Connectivity().onConnectivityChanged.listen(_apply);
    _timer = Timer.periodic(const Duration(seconds: 40), (_) => probe());
    probe();
  }

  void reportOk() {
    _lastOk = DateTime.now();
    _fails = 0;
    if (!online && _link) _set(true);
  }

  void _set(bool v) {
    if (online == v) return;
    online = v;
    _remember();
    notifyListeners();
  }

  void _apply(List<ConnectivityResult> r) {
    _link = r.isNotEmpty && !r.every((e) => e == ConnectivityResult.none);
    final fast = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    if (fast != wifi) {
      wifi = fast;
      notifyListeners();
    }
    if (!_link) {
      _fails = 0;
      _set(false);
    } else {
      probe();
    }
  }

  Future<bool> _ping(String url) async {
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
      return r.statusCode == 204 || r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> probe() async {
    if (_probing || !_link) return;
    _probing = true;
    try {
      final results = await Future.wait(_probes.map(_ping));
      if (results.any((e) => e)) {
        reportOk();
      } else if (DateTime.now().difference(_lastOk) > const Duration(seconds: 60)) {
        _fails++;
        if (_fails >= 2) _set(false);
      }
    } finally {
      _probing = false;
    }
  }

  Future<void> _remember() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('last_online', online);
  }

  int get autoBitrate {
    if (!online) return 96;
    return wifi ? 320 : 160;
  }

  void stop() {
    _sub?.cancel();
    _timer?.cancel();
  }
}
