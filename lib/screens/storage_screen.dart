import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../services/download_service.dart';
import '../theme/app_theme.dart';
import '../widgets/keycap.dart';
import '../widgets/settings_parts.dart';
import '../widgets/toast.dart';

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});
  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  int _temp = 0;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    var n = 0;
    try {
      final dir = await getTemporaryDirectory();
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (e is File) n += await e.length();
      }
    } catch (_) {}
    if (mounted) setState(() => _temp = n);
  }

  Future<void> _clearTemp() async {
    try {
      final dir = await getTemporaryDirectory();
      await for (final e in dir.list(followLinks: false)) {
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    } catch (_) {}
    await _measure();
  }

  String _size(int bytes) {
    if (bytes >= 1073741824) return '${(bytes / 1073741824).toStringAsFixed(2)} GB';
    if (bytes >= 1048576) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  Widget _bar(ColorScheme cs, String label, int bytes, int total, int songs) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            Text(_size(bytes), style: monoStyle(size: 13, color: cs.onSurfaceVariant)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: total == 0 ? 0 : bytes / total, minHeight: 7, backgroundColor: cs.surfaceContainerHighest),
          ),
          const SizedBox(height: 6),
          Text('$songs ${songs == 1 ? 'song' : 'songs'}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: DownloadService.i,
      builder: (_, __) {
        final ds = DownloadService.i;
        final manual = ds.bytesOf('manual');
        final auto = ds.bytesOf('cache');
        final smart = ds.bytesOf('smart');
        final total = manual + auto + smart + _temp;
        return SettingsPage(title: 'Storage', children: [
          SettingsGroup(children: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('USED BY ZUNELY', style: monoStyle(size: 11, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(_size(total), style: monoStyle(size: 30, color: cs.onSurface, weight: FontWeight.w700)),
              ]),
            ),
          ]),
          SettingsGroup(title: 'Breakdown', children: [
            _bar(cs, 'Downloads you chose', manual, total, ds.countOf('manual')),
            _bar(cs, 'Saved while you listened', auto, total, ds.countOf('cache')),
            _bar(cs, 'Smart downloads', smart, total, ds.countOf('smart')),
            _bar(cs, 'Temporary files', _temp, total, 0),
            const SizedBox(height: 12),
          ]),
          SettingsGroup(title: 'Clean up', children: [
            SettingsRow('Clear songs saved while listening', hint: _size(auto), onTap: auto == 0 ? null : () => ds.clearKind('cache')),
            SettingsRow('Clear smart downloads', hint: _size(smart), onTap: smart == 0 ? null : () => ds.clearKind('smart')),
            SettingsRow('Clear temporary files', hint: _size(_temp), onTap: _temp == 0 ? null : _clearTemp),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Keycap(
              accent: true,
              height: 54,
              radius: 18,
              onTap: () async {
                await ds.clearKind('cache');
                await ds.clearKind('smart');
                await ds.cleanupStale();
                await _clearTemp();
                if (context.mounted) ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Cleaned up')));
              },
              child: const Text('Clean up everything safe to remove'),
            ),
          ),
        ]);
      },
    );
  }
}
