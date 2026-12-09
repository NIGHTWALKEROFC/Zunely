import 'dart:io';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/config.dart';
import '../models/track.dart';
import '../widgets/logo.dart';

class ShareService {
  static String? _site;
  static bool ownSite = false;

  static Future<String> site() async {
    if (_site != null) return _site!;
    try {
      final d = await FirebaseFirestore.instance.doc('config/site').get();
      final u = '${d.data()?['websiteUrl'] ?? ''}';
      ownSite = u.startsWith('https://');
      _site = ownSite ? u : Config.developerSite;
    } catch (_) {
      _site = Config.developerSite;
    }
    return _site!;
  }

  static Future<void> shareSong(Track t) async {
    final home = await site();
    final link = t.id.startsWith('yt:') ? '\nhttps://youtu.be/${t.id.substring(3)}' : '';
    final text = 'Listening to ${t.title} by ${t.artist} on Zunely$link\n$home';
    final file = await _card(t);
    if (file != null) {
      await Share.shareXFiles([XFile(file.path)], text: text);
    } else {
      await Share.share(text);
    }
  }

  static Future<void> shareText(String text) => Share.share(text);

  static Future<ui.Image?> _image(String url) async {
    if (url.isEmpty) return null;
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final codec = await ui.instantiateImageCodec(r.bodyBytes, targetWidth: 900);
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }

  static void _text(Canvas c, String text, double x, double y, double size, Color color, {int lines = 2, double width = 900}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color, height: 1.15)),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '...',
    )..layout(maxWidth: width);
    tp.paint(c, Offset(x, y));
  }

  static Future<File?> _card(Track t) async {
    try {
      const w = 1080.0;
      const h = 1350.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
      c.drawRect(
        const Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), const [Color(0xFF2A1238), Color(0xFF09090E)]),
      );
      final art = await _image(t.art);
      final box = RRect.fromRectAndRadius(const Rect.fromLTWH(90, 130, 900, 900), const Radius.circular(48));
      c.drawRRect(
        box.shift(const Offset(0, 24)),
        Paint()
          ..color = Colors.black54
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
      );
      c.save();
      c.clipRRect(box);
      if (art != null) {
        paintImage(canvas: c, rect: box.outerRect, image: art, fit: BoxFit.cover);
      } else {
        c.drawRect(box.outerRect, Paint()..color = const Color(0xFF26262D));
      }
      c.restore();
      _text(c, t.title, 90, 1066, 54, Colors.white);
      _text(c, t.artist, 90, 1176, 36, const Color(0xB3FFFFFF), lines: 1);
      paintZunelyMark(c, const Rect.fromLTWH(90, 1246, 64, 64));
      _text(c, 'Zunely', 172, 1258, 40, Colors.white, lines: 1, width: 400);
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return null;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/zunely_share.png');
      await f.writeAsBytes(bytes.buffer.asUint8List());
      return f;
    } catch (_) {
      return null;
    }
  }
}
