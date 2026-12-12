import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final int code;
  final String name, url, notes;
  final bool force;
  UpdateInfo(this.code, this.name, this.url, this.notes, this.force);
}

class UpdateService {
  static final available = ValueNotifier<UpdateInfo?>(null);

  static Future<int> currentCode() async =>
      int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;

  static Future<UpdateInfo?> _fetch() async {
    try {
      final d = await FirebaseFirestore.instance.doc('config/app').get();
      final m = d.data();
      if (m == null) return null;
      return UpdateInfo(
        (m['versionCode'] ?? 0) as int,
        '${m['versionName'] ?? ''}',
        '${m['apkUrl'] ?? ''}',
        '${m['changelog'] ?? ''}',
        m['force'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<UpdateInfo?> check() async {
    final info = await _fetch();
    final cur = await currentCode();
    final newer = info != null && info.code > cur && info.url.startsWith('https://');
    available.value = newer ? info : null;
    return available.value;
  }

  static Future<String> download(UpdateInfo info, void Function(double) onProgress) async {
    final dir = await getExternalStorageDirectory() ?? await getTemporaryDirectory();
    if (!info.url.startsWith('https://')) throw Exception('blocked');
    final path = '${dir.path}/zunely-${info.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}.apk';
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(info.url)));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength ?? 0;
      final sink = File(path).openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress(got / total);
      }
      await sink.close();
    } finally {
      client.close();
    }
    return path;
  }
}

class AppEvents {
  static Future<void> run(BuildContext context) async {
    await _whatsNew(context);
    if (!context.mounted) return;
    await _announcement(context);
    if (!context.mounted) return;
    final info = await UpdateService.check();
    if (info != null && context.mounted) await showUpdateDialog(context, info);
  }

  static Future<void> _whatsNew(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    final cur = await UpdateService.currentCode();
    final seen = p.getInt('seenCode');
    await p.setInt('seenCode', cur);
    if (seen == null || cur <= seen) return;
    final info = await UpdateService._fetch();
    if (info == null || info.code != cur || info.notes.isEmpty || !context.mounted) return;
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("What's new in ${info.name}"),
        content: SingleChildScrollView(child: Text(info.notes)),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Got it'))],
      ),
    );
  }

  static Future<void> _announcement(BuildContext context) async {
    try {
      final q = await FirebaseFirestore.instance
          .collection('announcements')
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();
      if (q.docs.isEmpty) return;
      final d = q.docs.first;
      final m = d.data();
      final p = await SharedPreferences.getInstance();
      if (m['active'] != true || p.getString('seenAnnouncement') == d.id) return;
      await p.setString('seenAnnouncement', d.id);
      if (!context.mounted) return;
      final label = '${m['buttonLabel'] ?? ''}';
      final link = '${m['buttonUrl'] ?? ''}';
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('${m['title'] ?? ''}'),
          content: SingleChildScrollView(child: Text('${m['body'] ?? ''}')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
            if (label.isNotEmpty && link.isNotEmpty)
              FilledButton(
                onPressed: () {
                  launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
                  Navigator.pop(context);
                },
                child: Text(label),
              ),
          ],
        ),
      );
    } catch (_) {}
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) => showDialog(
      context: context,
      barrierDismissible: !info.force,
      builder: (_) => PopScope(canPop: !info.force, child: _UpdateDialog(info)),
    );

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  const _UpdateDialog(this.info);
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? progress;
  String? error;

  Future<void> _start() async {
    setState(() => error = null);

    if (!await Permission.requestInstallPackages.isGranted) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Allow installs from Zunely'),
          content: const Text(
              'To install the update, Android needs "Install unknown apps" turned on for Zunely. '
              'Tap Open settings, switch it on, then come back.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Open settings')),
          ],
        ),
      );
      if (go != true) return;
      final st = await Permission.requestInstallPackages.request();
      if (!st.isGranted) {
        if (mounted) setState(() => error = 'Permission is still off. Turn it on and tap Download again.');
        return;
      }
    }

    setState(() => progress = 0);
    try {
      final path = await UpdateService.download(widget.info, (p) {
        if (mounted) setState(() => progress = p);
      });
      await OpenFilex.open(path, type: 'application/vnd.android.package-archive');
      if (mounted) setState(() => progress = null);
    } catch (_) {
      if (mounted) {
        setState(() {
          progress = null;
          error = 'Download failed. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final cs = Theme.of(context).colorScheme;
    final downloading = progress != null;
    return AlertDialog(
      title: Text('Update ${info.name} is ready'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (info.notes.isNotEmpty) Text(info.notes),
            if (downloading) ...[
              const SizedBox(height: 18),
              LinearProgressIndicator(
                value: progress,
                color: cs.primary,
                backgroundColor: cs.surfaceContainerHighest,
                minHeight: 6,
              ),
              const SizedBox(height: 8),
              Text('Downloading ${(progress! * 100).toStringAsFixed(0)}%'),
            ],
            if (error != null) ...[
              const SizedBox(height: 14),
              Text(error!, style: TextStyle(color: cs.error)),
            ],
          ],
        ),
      ),
      actions: [
        if (!info.force && !downloading)
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later')),
        FilledButton(
          onPressed: downloading ? null : _start,
          child: Text(error != null ? 'Try again' : 'Download'),
        ),
      ],
    );
  }
}
