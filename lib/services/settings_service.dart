import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService extends ChangeNotifier {
  SettingsService._();
  static final i = SettingsService._();

  late SharedPreferences _p;
  bool autoplay = true;
  bool skipSilence = false;
  double speed = 1.0;
  bool eqEnabled = false;
  List<double> eqGains = [];

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    autoplay = _p.getBool('autoplay') ?? true;
    skipSilence = _p.getBool('skipSilence') ?? false;
    speed = _p.getDouble('speed') ?? 1.0;
    eqEnabled = _p.getBool('eqEnabled') ?? false;
    eqGains = [for (final g in _p.getStringList('eqGains') ?? <String>[]) double.parse(g)];
  }

  Future<void> setAutoplay(bool v) async {
    autoplay = v;
    notifyListeners();
    await _p.setBool('autoplay', v);
  }

  Future<void> setSkipSilence(bool v) async {
    skipSilence = v;
    notifyListeners();
    await _p.setBool('skipSilence', v);
  }

  Future<void> setSpeed(double v) async {
    speed = v;
    notifyListeners();
    await _p.setDouble('speed', v);
  }

  Future<void> setEq({bool? enabled, List<double>? gains}) async {
    if (enabled != null) eqEnabled = enabled;
    if (gains != null) eqGains = gains;
    notifyListeners();
    await _p.setBool('eqEnabled', eqEnabled);
    await _p.setStringList('eqGains', [for (final g in eqGains) g.toString()]);
  }
}

class SearchHistory {
  static const _key = 'search_history';

  static Future<List<String>> load() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_key) ?? [];
  }

  static Future<void> add(String q) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(_key) ?? [];
    list.removeWhere((e) => e.toLowerCase() == q.toLowerCase());
    list.insert(0, q);
    await p.setStringList(_key, list.take(10).toList());
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}
