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
  bool carAutoPlay = false;
  bool carAutoPause = true;
  bool chargerOnly = false;
  bool smartCleanup = false;
  bool albumFadeOnly = true;
  int librarySort = 0;
  int loudness = 0;
  bool autoSlide = true;
  bool offlineMode = false;
  bool offlinePrompted = false;
  bool timeMixes = true;
  bool dataSaver = false;
  bool askDownload = true;
  int downloadQuality = 3;
  bool keepLiked = false;
  bool keepPlaylists = false;
  bool wifiOnly = false;
  int storageLimitMb = 1024;
  int crossfade = 0;
  double speed = 1.0;
  int quality = 0;
  bool eqEnabled = false;
  List<double> eqGains = [];

  int get bitrate {
    final base = quality == 0 ? ConnectivityService.i.autoBitrate : qualityRates[quality];
    if (dataSaver && !ConnectivityService.i.wifi && base > 96) return 96;
    return base;
  }

  int get downloadBitrate => qualityRates[downloadQuality];

  double get downloadFraction {
    final b = downloadBitrate;
    if (b >= 320) return 1;
    if (b >= 160) return 0.66;
    if (b >= 96) return 0.33;
    return 0;
  }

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
    carAutoPlay = _p.getBool('carAutoPlay') ?? false;
    carAutoPause = _p.getBool('carAutoPause') ?? true;
    chargerOnly = _p.getBool('chargerOnly') ?? false;
    smartCleanup = _p.getBool('smartCleanup') ?? false;
    albumFadeOnly = _p.getBool('albumFadeOnly') ?? true;
    librarySort = (_p.getInt('librarySort') ?? 0).clamp(0, 2);
    loudness = (_p.getInt('loudness') ?? 0).clamp(0, 3);
    autoSlide = _p.getBool('autoSlide') ?? true;
    offlineMode = _p.getBool('offlineMode') ?? false;
    offlinePrompted = _p.getBool('offlinePrompted') ?? false;
    timeMixes = _p.getBool('timeMixes') ?? true;
    dataSaver = _p.getBool('dataSaver') ?? false;
    askDownload = _p.getBool('askDownload') ?? true;
    downloadQuality = (_p.getInt('downloadQuality') ?? 3).clamp(1, qualityRates.length - 1);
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

  Future<void> setChargerOnly(bool v) async {
    chargerOnly = v;
    notifyListeners();
    await _p.setBool('chargerOnly', v);
  }

  Future<void> setSmartCleanup(bool v) async {
    smartCleanup = v;
    notifyListeners();
    await _p.setBool('smartCleanup', v);
  }

  Future<void> setAlbumFadeOnly(bool v) async {
    albumFadeOnly = v;
    notifyListeners();
    await _p.setBool('albumFadeOnly', v);
  }

  Future<void> setLibrarySort(int v) async {
    librarySort = v.clamp(0, 2);
    notifyListeners();
    await _p.setInt('librarySort', librarySort);
  }

  Future<void> setCarAutoPlay(bool v) async {
    carAutoPlay = v;
    notifyListeners();
    await _p.setBool('carAutoPlay', v);
  }

  Future<void> setCarAutoPause(bool v) async {
    carAutoPause = v;
    notifyListeners();
    await _p.setBool('carAutoPause', v);
  }

  Future<void> setAutoplay(bool v) async {
    autoplay = v;
    notifyListeners();
    await _p.setBool('autoplay', v);
  }

  Future<void> setLoudness(int v) async {
    loudness = v.clamp(0, 3);
    notifyListeners();
    await _p.setInt('loudness', loudness);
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

  Future<void> setDataSaver(bool v) async {
    dataSaver = v;
    notifyListeners();
    await _p.setBool('dataSaver', v);
  }

  Future<void> setAskDownload(bool v) async {
    askDownload = v;
    notifyListeners();
    await _p.setBool('askDownload', v);
  }

  Future<void> setDownloadQuality(int v) async {
    downloadQuality = v.clamp(1, qualityRates.length - 1);
    notifyListeners();
    await _p.setInt('downloadQuality', downloadQuality);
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
        'ld': loudness,
        'as': autoSlide,
        'sp': speed,
        'om': offlineMode,
        'tm': timeMixes,
        'ds': dataSaver,
        'ad': askDownload,
        'dq': downloadQuality,
        'kl': keepLiked,
        'kp': keepPlaylists,
        'wo': wifiOnly,
        'sl': storageLimitMb,
        'cf': crossfade,
      };

  Future<void> apply(Map<String, dynamic> m) async {
    quality = ((m['q'] ?? quality) as int).clamp(0, qualityRates.length - 1);
    autoplay = (m['ap'] ?? autoplay) as bool;
    loudness = ((m['ld'] ?? loudness) as num).toInt().clamp(0, 3);
    autoSlide = (m['as'] ?? autoSlide) as bool;
    speed = ((m['sp'] ?? speed) as num).toDouble();
    offlineMode = (m['om'] ?? offlineMode) as bool;
    timeMixes = (m['tm'] ?? timeMixes) as bool;
    dataSaver = (m['ds'] ?? dataSaver) as bool;
    askDownload = (m['ad'] ?? askDownload) as bool;
    downloadQuality = ((m['dq'] ?? downloadQuality) as int).clamp(1, qualityRates.length - 1);
    keepLiked = (m['kl'] ?? keepLiked) as bool;
    keepPlaylists = (m['kp'] ?? keepPlaylists) as bool;
    wifiOnly = (m['wo'] ?? wifiOnly) as bool;
    storageLimitMb = (m['sl'] ?? storageLimitMb) as int;
    crossfade = (m['cf'] ?? crossfade) as int;
    await _p.setInt('quality2', quality);
    await _p.setBool('autoplay', autoplay);
    await _p.setInt('loudness', loudness);
    await _p.setBool('autoSlide', autoSlide);
    await _p.setDouble('speed', speed);
    await _p.setBool('offlineMode', offlineMode);
    await _p.setBool('timeMixes', timeMixes);
    await _p.setBool('dataSaver', dataSaver);
    await _p.setBool('askDownload', askDownload);
    await _p.setInt('downloadQuality', downloadQuality);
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
