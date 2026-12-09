import 'dart:io';
import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/track.dart';

class WidgetService {
  static String _art = '';

  static Future<void> update(Track t, bool playing) async {
    try {
      await HomeWidget.saveWidgetData<String>('title', t.title);
      await HomeWidget.saveWidgetData<String>('artist', t.artist);
      await HomeWidget.saveWidgetData<bool>('playing', playing);
      if (t.art.isNotEmpty && t.art != _art) {
        final r = await http.get(Uri.parse(t.art)).timeout(const Duration(seconds: 8));
        if (r.statusCode == 200) {
          final dir = await getTemporaryDirectory();
          final f = File('${dir.path}/widget_art.jpg');
          await f.writeAsBytes(r.bodyBytes);
          _art = t.art;
          await HomeWidget.saveWidgetData<String>('art', f.path);
        }
      }
      await HomeWidget.updateWidget(androidName: 'ZunelyWidget');
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      _art = '';
      await HomeWidget.saveWidgetData<String>('title', 'Zunely');
      await HomeWidget.saveWidgetData<String>('artist', 'Open the app to play music');
      await HomeWidget.saveWidgetData<bool>('playing', false);
      await HomeWidget.saveWidgetData<String>('art', '');
      await HomeWidget.updateWidget(androidName: 'ZunelyWidget');
    } catch (_) {}
  }
}
