import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ConnectivityService extends ChangeNotifier {
  ConnectivityService._();
  static final i = ConnectivityService._();

  bool online = true;
  bool wifi = true;
  bool _link = true;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _timer;
  bool _probing = false;

  Future<void> start() async {
    final p = await SharedPreferences.getInstance();
    online = p.getBool('last_online') ?? true;
    _apply(await Connectivity().checkConnectivity());
    _sub = Connectivity().onConnectivityChanged.listen(_apply);
    _timer = Timer.periodic(const Duration(seconds: 25), (_) => probe());
    probe();
  }

  void _apply(List<ConnectivityResult> r) {
    _link = r.isNotEmpty && !r.every((e) => e == ConnectivityResult.none);
    final fast = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    var changed = false;
    if (fast != wifi) {
      wifi = fast;
      changed = true;
    }
    if (!_link && online) {
      online = false;
      changed = true;
      _remember();
    }
    if (changed) notifyListeners();
    if (_link) probe();
  }

  Future<void> probe() async {
    if (_probing) return;
    _probing = true;
    var ok = false;
    if (_link) {
      try {
        final r = await http.get(Uri.parse('https://connectivitycheck.gstatic.com/generate_204')).timeout(const Duration(seconds: 3));
        ok = r.statusCode == 204 || r.statusCode == 200;
      } catch (_) {
        ok = false;
      }
    }
    _probing = false;
    if (ok != online) {
      online = ok;
      _remember();
      notifyListeners();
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
