import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityService extends ChangeNotifier {
  ConnectivityService._();
  static final i = ConnectivityService._();

  bool online = true;
  bool wifi = true;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  Future<void> start() async {
    _apply(await Connectivity().checkConnectivity());
    _sub = Connectivity().onConnectivityChanged.listen(_apply);
  }

  void _apply(List<ConnectivityResult> r) {
    final on = r.isNotEmpty && !r.every((e) => e == ConnectivityResult.none);
    final fast = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    if (on != online || fast != wifi) {
      online = on;
      wifi = fast;
      notifyListeners();
    }
  }

  int get autoBitrate {
    if (!online) return 96;
    return wifi ? 320 : 160;
  }

  void stop() => _sub?.cancel();
}
