import 'package:flutter/material.dart';
import '../services/download_service.dart';
import '../services/settings_service.dart';
import '../widgets/choice_sheet.dart';
import '../widgets/settings_parts.dart';
import 'downloads_screen.dart';

class DownloadSettingsScreen extends StatelessWidget {
  const DownloadSettingsScreen({super.key});

  String _size(int mb) => mb >= 1024 ? '${(mb / 1024).toStringAsFixed(mb % 1024 == 0 ? 0 : 1)} GB' : '$mb MB';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: ListenableBuilder(
        listenable: Listenable.merge([SettingsService.i, DownloadService.i]),
        builder: (_, __) {
          final s = SettingsService.i;
          final ds = DownloadService.i;
          return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            SettingsRow(
              'Your downloads',
              value: '${ds.tracks.length} songs',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
            ),
            const SettingsHeader('Saving songs'),
            SettingsSwitch('Save songs as I play them', s.offlineMode, s.setOfflineMode,
                hint: 'Songs you listen to are kept on this phone for offline use'),
            SettingsSwitch('Keep liked songs', s.keepLiked, s.setKeepLiked, hint: 'Always available offline'),
            SettingsSwitch('Keep my playlists', s.keepPlaylists, s.setKeepPlaylists, hint: 'Always available offline'),
            const SettingsHeader('Network'),
            SettingsRow(
              'Download over',
              value: s.wifiOnly ? 'Wi-Fi only' : 'Wi-Fi and mobile data',
              onTap: () => showChoiceSheet(
                context,
                title: 'Download over',
                labels: const ['Wi-Fi only', 'Wi-Fi and mobile data'],
                selected: s.wifiOnly ? 0 : 1,
                onPick: (i) => s.setWifiOnly(i == 0),
              ),
            ),
            SettingsSwitch('Data saver', s.dataSaver, s.setDataSaver, hint: 'Streams at lower quality on mobile data'),
            const SettingsHeader('Quality'),
            SettingsRow(
              'Download quality',
              value: SettingsService.qualityNames[s.downloadQuality],
              onTap: () => showChoiceSheet(
                context,
                title: 'Download quality',
                labels: SettingsService.qualityNames.sublist(1),
                hints: [for (final r in SettingsService.qualityRates.sublist(1)) '$r kbps'],
                selected: s.downloadQuality - 1,
                onPick: (i) => s.setDownloadQuality(i + 1),
              ),
            ),
            SettingsSwitch('Ask before downloading', s.askDownload, s.setAskDownload),
            const SettingsHeader('Storage'),
            SettingsRow(
              'Storage limit',
              value: _size(s.storageLimitMb),
              onTap: () => showChoiceSheet(
                context,
                title: 'Storage limit',
                labels: [for (final mb in const [512, 1024, 2048, 4096, 8192]) _size(mb)],
                hints: const ['Auto-saved songs only', 'Auto-saved songs only', 'Auto-saved songs only', 'Auto-saved songs only', 'Auto-saved songs only'],
                selected: const [512, 1024, 2048, 4096, 8192].indexOf(s.storageLimitMb).clamp(0, 4),
                onPick: (i) => s.setStorageLimit(const [512, 1024, 2048, 4096, 8192][i]),
              ),
            ),
            SettingsRow('Used on this phone', value: '${(ds.totalBytes / 1048576).toStringAsFixed(0)} MB'),
            SettingsRow(
              'Delete all downloads',
              color: ds.tracks.isEmpty ? cs.onSurfaceVariant : cs.error,
              onTap: ds.tracks.isEmpty
                  ? null
                  : () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          title: const Text('Delete all downloads?'),
                          content: const Text('Downloaded songs will be removed from this phone.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
                          ],
                        ),
                      );
                      if (ok == true) await ds.removeAll();
                    },
            ),
          ]);
        },
      ),
    );
  }
}
