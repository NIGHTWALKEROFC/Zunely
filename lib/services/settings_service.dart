import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'cloud_backup.dart';
import 'connectivity_service.dart';

class SettingsService extends ChangeNotifier {
  SettingsService._();
  static final i = SettingsService._();

  static const qualityNames = ['Auto', 'Low', 'Normal', 'High', 'Very high'];
  static const qualityRates = [0, 48, 96, 160, 320];

  late SharedPreferences _p;
  bool autoplay = true;
  bool skipSilence = false;
  bool autoSlide = true;
  bool offlineMode = false;
  bool offlinePrompted = false;
  bool timeMixes = true;
  bool keepLiked = false;
  bool keepPlaylists = false;
  bool wifiOnly = false;
  int storageLimitMb = 1024;
  int crossfade = 0;
  double speed = 1.0;
  int quality = 0;
  bool eqEnabled = false;
  List<double> eqGains = [];

  int get bitrate => quality == 0 ? ConnectivityService.i.autoBitrate : qualityRates[quality];

  double get qualityFraction {
    final b = bitrate;
    if (b >= 320) return 1;
    if (b >= 160) return 0.66;
    if (b >= 96) return 0.33;
    return 0;
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    autoplay = _p.getBool('autoplay') ?? true;
    skipSilence = _p.getBool('skipSilence') ?? false;
    autoSlide = _p.getBool('autoSlide') ?? true;
    offlineMode = _p.getBool('offlineMode') ?? false;
    offlinePrompted = _p.getBool('offlinePrompted') ?? false;
    timeMixes = _p.getBool('timeMixes') ?? true;
    keepLiked = _p.getBool('keepLiked') ?? false;
    keepPlaylists = _p.getBool('keepPlaylists') ?? false;
    wifiOnly = _p.getBool('wifiOnly') ?? false;
    storageLimitMb = _p.getInt('storageLimitMb') ?? 1024;
    crossfade = _p.getInt('crossfade') ?? 0;
    speed = _p.getDouble('speed') ?? 1.0;
    quality = (_p.getInt('quality2') ?? 0).clamp(0, qualityRates.length - 1);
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

  Future<void> setOfflineMode(bool v) async {
    offlineMode = v;
    notifyListeners();
    await _p.setBool('offlineMode', v);
  }

  Future<void> setTimeMixes(bool v) async {
    timeMixes = v;
    notifyListeners();
    await _p.setBool('timeMixes', v);
  }

  Future<void> setKeepLiked(bool v) async {
    keepLiked = v;
    notifyListeners();
    await _p.setBool('keepLiked', v);
  }

  Future<void> setKeepPlaylists(bool v) async {
    keepPlaylists = v;
    notifyListeners();
    await _p.setBool('keepPlaylists', v);
  }

  Future<void> setWifiOnly(bool v) async {
    wifiOnly = v;
    notifyListeners();
    await _p.setBool('wifiOnly', v);
  }

  Future<void> setStorageLimit(int mb) async {
    storageLimitMb = mb;
    notifyListeners();
    await _p.setInt('storageLimitMb', mb);
  }

  Future<void> setCrossfade(int seconds) async {
    crossfade = seconds;
    notifyListeners();
    await _p.setInt('crossfade', seconds);
  }

  Map<String, dynamic> export() => {
        'q': quality,
        'ap': autoplay,
        'ss': skipSilence,
        'as': autoSlide,
        'sp': speed,
        'om': offlineMode,
        'tm': timeMixes,
        'kl': keepLiked,
        'kp': keepPlaylists,
        'wo': wifiOnly,
        'sl': storageLimitMb,
        'cf': crossfade,
      };

  Future<void> apply(Map<String, dynamic> m) async {
    quality = ((m['q'] ?? quality) as int).clamp(0, qualityRates.length - 1);
    autoplay = (m['ap'] ?? autoplay) as bool;
    skipSilence = (m['ss'] ?? skipSilence) as bool;
    autoSlide = (m['as'] ?? autoSlide) as bool;
    speed = ((m['sp'] ?? speed) as num).toDouble();
    offlineMode = (m['om'] ?? offlineMode) as bool;
    timeMixes = (m['tm'] ?? timeMixes) as bool;
    keepLiked = (m['kl'] ?? keepLiked) as bool;
    keepPlaylists = (m['kp'] ?? keepPlaylists) as bool;
    wifiOnly = (m['wo'] ?? wifiOnly) as bool;
    storageLimitMb = (m['sl'] ?? storageLimitMb) as int;
    crossfade = (m['cf'] ?? crossfade) as int;
    await _p.setInt('quality2', quality);
    await _p.setBool('autoplay', autoplay);
    await _p.setBool('skipSilence', skipSilence);
    await _p.setBool('autoSlide', autoSlide);
    await _p.setDouble('speed', speed);
    await _p.setBool('offlineMode', offlineMode);
    await _p.setBool('timeMixes', timeMixes);
    await _p.setBool('keepLiked', keepLiked);
    await _p.setBool('keepPlaylists', keepPlaylists);
    await _p.setBool('wifiOnly', wifiOnly);
    await _p.setInt('storageLimitMb', storageLimitMb);
    await _p.setInt('crossfade', crossfade);
    notifyListeners();
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    CloudBackup.markDirty();
  }

  Future<void> setOfflinePrompted() async {
    offlinePrompted = true;
    await _p.setBool('offlinePrompted', true);
  }

  Future<void> setQuality(int v) async {
    quality = v;
    notifyListeners();
    await _p.setInt('quality2', v);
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
  static String get _key => Account.key('search_history');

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
    CloudBackup.markDirty();
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }

  static Future<void> replace(List<String> items) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, items.take(10).toList());
  }
}
