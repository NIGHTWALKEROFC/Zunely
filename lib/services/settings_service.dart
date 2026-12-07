import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService extends ChangeNotifier {
  SettingsService._();
  static final i = SettingsService._();

  static const qualityNames = ['Data saver', 'Normal', 'High', 'Very high'];
  static const qualityRates = [48, 96, 160, 320];

  late SharedPreferences _p;
  bool autoplay = true;
  bool skipSilence = false;
  bool autoSlide = true;
  bool useSaavn = true;
  bool useYoutube = true;
  double speed = 1.0;
  int quality = 2;
  bool eqEnabled = false;
  List<double> eqGains = [];

  int get bitrate => qualityRates[quality];

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    autoplay = _p.getBool('autoplay') ?? true;
    skipSilence = _p.getBool('skipSilence') ?? false;
    autoSlide = _p.getBool('autoSlide') ?? true;
    useSaavn = _p.getBool('useSaavn') ?? true;
    useYoutube = _p.getBool('useYoutube') ?? true;
    speed = _p.getDouble('speed') ?? 1.0;
    quality = (_p.getInt('quality') ?? 2).clamp(0, qualityRates.length - 1);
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

  Future<void> setAutoSlide(bool v) async {
    autoSlide = v;
    notifyListeners();
    await _p.setBool('autoSlide', v);
  }

  Future<void> setUseSaavn(bool v) async {
    useSaavn = v;
    notifyListeners();
    await _p.setBool('useSaavn', v);
  }

  Future<void> setUseYoutube(bool v) async {
    useYoutube = v;
    notifyListeners();
    await _p.setBool('useYoutube', v);
  }

  Future<void> setQuality(int v) async {
    quality = v;
    notifyListeners();
    await _p.setInt('quality', v);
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
