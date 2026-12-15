import 'package:flutter/material.dart';
import '../services/download_service.dart';
import '../services/settings_service.dart';
import '../widgets/background_access.dart';
import '../widgets/choice_sheet.dart';
import '../widgets/settings_parts.dart';
import 'downloads_screen.dart';
import 'storage_screen.dart';

class DownloadSettingsScreen extends StatelessWidget {
  const DownloadSettingsScreen({super.key});

  String _size(int mb) => mb >= 1024 ? '${(mb / 1024).toStringAsFixed(mb % 1024 == 0 ? 0 : 1)} GB' : '$mb MB';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([SettingsService.i, DownloadService.i]),
      builder: (_, __) {
        final s = SettingsService.i;
        final ds = DownloadService.i;
        const limits = [512, 1024, 2048, 4096, 8192];
        return SettingsPage(title: 'Downloads', children: [
          SettingsGroup(children: [
            SettingsRow(
              'Your downloads',
              value: '${ds.tracks.length} songs',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
            ),
          ]),
          SettingsGroup(title: 'Saving songs', children: [
            SettingsSwitch('Save songs as I play them', s.offlineMode, s.setOfflineMode, hint: 'Played songs are kept on this phone for offline use'),
            SettingsSwitch('Keep liked songs', s.keepLiked, s.setKeepLiked, hint: 'Always available offline'),
            SettingsSwitch('Keep my playlists', s.keepPlaylists, s.setKeepPlaylists, hint: 'Always available offline'),
          ]),
          SettingsGroup(title: 'Network', children: [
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
          ]),
          SettingsGroup(title: 'Battery and cleanup', children: [
            SettingsSwitch('Big downloads only on charger', s.chargerOnly, s.setChargerOnly,
                hint: 'Batches of 10 or more songs wait until the phone is charging'),
            const BackgroundAccessRow(),
            SettingsSwitch('Remove songs I have not played in 60 days', s.smartCleanup, s.setSmartCleanup,
                hint: 'Checked once a day. Liked songs and playlist songs stay when kept above'),
          ]),
          SettingsGroup(title: 'Quality', children: [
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
          ]),
          SettingsGroup(title: 'Storage', children: [
            SettingsRow(
              'Storage limit',
              value: _size(s.storageLimitMb),
              hint: 'Applies to songs saved automatically',
              onTap: () => showChoiceSheet(
                context,
                title: 'Storage limit',
                labels: [for (final mb in limits) _size(mb)],
                selected: limits.indexOf(s.storageLimitMb).clamp(0, limits.length - 1),
                onPick: (i) => s.setStorageLimit(limits[i]),
              ),
            ),
            SettingsRow('Storage', value: '${(ds.totalBytes / 1048576).toStringAsFixed(0)} MB', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StorageScreen()))),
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
          ]),
        ]);
      },
    );
  }
}
