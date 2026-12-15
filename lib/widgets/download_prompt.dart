import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/settings_service.dart';
import 'background_access.dart';
import 'toast.dart';

Future<void> downloadMany(BuildContext context, List<Track> tracks) async {
  final ds = DownloadService.i;
  final todo = [for (final t in tracks) if (ds.canDownload(t) && !ds.isDownloaded(t.id)) t];
  final messenger = ScaffoldMessenger.of(context);
  if (todo.isEmpty) {
    messenger.toast(const SnackBar(content: Text('Already downloaded')));
    return;
  }
  final s = SettingsService.i;
  if (s.askDownload) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) {
        var dontAsk = false;
        return StatefulBuilder(
          builder: (_, set) {
            final seconds = todo.fold<int>(0, (a, t) => a + (t.seconds > 0 ? t.seconds : 200));
            final mb = (seconds * s.downloadBitrate * 1000 / 8 / 1048576).round();
            return AlertDialog(
              title: Text('Download ${todo.length} ${todo.length == 1 ? 'song' : 'songs'}?'),
              content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('About $mb MB at ${s.downloadBitrate} kbps'),
                const SizedBox(height: 14),
                const Text('Quality', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (var i = 1; i < SettingsService.qualityNames.length; i++)
                    ChoiceChip(
                      label: Text(SettingsService.qualityNames[i]),
                      selected: s.downloadQuality == i,
                      showCheckmark: false,
                      onSelected: (_) {
                        s.setDownloadQuality(i);
                        set(() {});
                      },
                    ),
                ]),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Wi-Fi only'),
                  value: s.wifiOnly,
                  onChanged: (v) {
                    s.setWifiOnly(v);
                    set(() {});
                  },
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text("Don't ask again"),
                  value: dontAsk,
                  onChanged: (v) => set(() => dontAsk = v ?? false),
                ),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                FilledButton(
                  onPressed: () {
                    if (dontAsk) s.setAskDownload(false);
                    Navigator.pop(d, true);
                  },
                  child: const Text('Download'),
                ),
              ],
            );
          },
        );
      },
    );
    if (ok != true) return;
  }
  ds.enqueue(todo);
  messenger.toast(SnackBar(content: Text('Added ${todo.length} ${todo.length == 1 ? 'song' : 'songs'} to downloads')));
  if (context.mounted) await BackgroundAccess.askForBigBatch(context, todo.length);
}
