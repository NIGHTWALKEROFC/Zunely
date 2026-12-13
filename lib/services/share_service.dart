import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/config.dart';
import '../models/track.dart';
import '../widgets/logo.dart';

class ShareService {
  static Future<String> site() async => Config.websiteHome;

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

  static Future<void> shareLyric(Track t, String line) async {
    final home = await site();
    final file = await _lyricCard(t, line);
    final text = '"$line"\n${t.title} - ${t.artist}\n$home';
    if (file != null) {
      await Share.shareXFiles([XFile(file.path)], text: text);
    } else {
      await Share.share(text);
    }
  }

  static Future<File?> _lyricCard(Track t, String line) async {
    try {
      const w = 1080.0;
      const h = 1350.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
      const full = Rect.fromLTWH(0, 0, w, h);
      c.drawRect(full, Paint()..color = const Color(0xFF0D0D0F));
      final art = await _image(t.art);
      if (art != null) {
        c.saveLayer(full, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 46, sigmaY: 46));
        paintImage(canvas: c, rect: const Rect.fromLTWH(-200, -200, w + 400, h + 400), image: art, fit: BoxFit.cover);
        c.restore();
      }
      c.drawRect(full, Paint()..color = const Color(0xB30D0D0F));
      final size = line.length > 90 ? 52.0 : line.length > 48 ? 64.0 : 78.0;
      final tp = TextPainter(
        text: TextSpan(text: line, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: Colors.white, height: 1.18, letterSpacing: -1.5)),
        textDirection: TextDirection.ltr,
        maxLines: 9,
        ellipsis: '...',
      )..layout(maxWidth: 900);
      tp.paint(c, Offset(90, ((h - 300) - tp.height) / 2));
      final cover = RRect.fromRectAndRadius(const Rect.fromLTWH(90, 1090, 140, 140), const Radius.circular(24));
      c.save();
      c.clipRRect(cover);
      if (art != null) {
        paintImage(canvas: c, rect: cover.outerRect, image: art, fit: BoxFit.cover);
      } else {
        c.drawRect(cover.outerRect, Paint()..color = const Color(0xFF26262D));
      }
      c.restore();
      _text(c, t.title, 258, 1106, 46, Colors.white, lines: 1, width: 730);
      _text(c, t.artist, 258, 1170, 34, const Color(0xB3FFFFFF), lines: 1, width: 730);
      paintZunelyMark(c, const Rect.fromLTWH(90, 1262, 44, 44));
      _text(c, 'Zunely', 148, 1266, 34, const Color(0xCCFFFFFF), lines: 1, width: 400);
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return null;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/zunely_lyric.png');
      await f.writeAsBytes(bytes.buffer.asUint8List());
      return f;
    } catch (_) {
      return null;
    }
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
          ..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), const [Color(0xFF1E1E22), Color(0xFF0D0D0F)]),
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
