import 'package:flutter/material.dart';
import '../services/play_log.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../services/user_service.dart';
import 'track_actions.dart';
import 'common.dart';
import 'toast.dart';

void showSpeedSheet(BuildContext context) {
  const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ListenableBuilder(
        listenable: SettingsService.i,
        builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Playback speed', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ),
          for (final s in speeds)
            ListTile(
              title: Text(s == 1.0 ? 'Normal' : '${s}x'),
              trailing: SettingsService.i.speed == s ? const Icon(Icons.check) : null,
              onTap: () async {
                await SettingsService.i.setSpeed(s);
                await PlayerService.i.applySettings();
                if (sheet.mounted) Navigator.pop(sheet);
              },
            ),
        ]),
      ),
    ),
  );
}

void showSleepSheet(BuildContext context) {
  final ps = PlayerService.i;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Sleep timer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
        ),
        if (ps.sleepAt != null || ps.sleepAfterSong)
          ListTile(
            leading: const Icon(Icons.timer_off_outlined),
            title: const Text('Turn off timer'),
            onTap: () {
              ps.setSleep(null);
              Navigator.pop(sheet);
            },
          ),
        for (final m in [15, 30, 45, 60])
          ListTile(
            leading: const Icon(Icons.bedtime_outlined),
            title: Text('$m minutes'),
            onTap: () {
              ps.setSleep(Duration(minutes: m));
              Navigator.pop(sheet);
            },
          ),
        ListTile(
          leading: const Icon(Icons.music_note_outlined),
          title: const Text('End of this song'),
          onTap: () {
            ps.setSleep(null, afterSong: true);
            Navigator.pop(sheet);
          },
        ),
      ]),
    ),
  );
}

void showQueueSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) => ListenableBuilder(
        listenable: PlayerService.i,
        builder: (_, __) {
          final ps = PlayerService.i;
          final cs = Theme.of(context).colorScheme;
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(children: [
                const Expanded(
                  child: Text('Queue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                TextButton(onPressed: () => showHistorySheet(context), child: const Text('History')),
                TextButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final name = await askName(sheet, title: 'Save queue as playlist');
                    if (name == null) return;
                    await UserService.createPlaylistWith(name, ps.queue);
                    messenger.toast(SnackBar(content: Text('Saved $name')));
                  },
                  child: const Text('Save as playlist'),
                ),
              ]),
            ),
            Expanded(
              child: ReorderableListView.builder(
                scrollController: controller,
                buildDefaultDragHandles: false,
                itemCount: ps.queue.length,
                onReorder: ps.moveInQueue,
                itemBuilder: (_, i) {
                  final t = ps.queue[i];
                  final now = i == ps.index;
                  return Dismissible(
                    key: ValueKey('q$i-${t.id}'),
                    direction: ps.queue.length > 1 ? DismissDirection.endToStart : DismissDirection.none,
                    background: Container(
                      color: cs.error.withOpacity(0.85),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                    ),
                    onDismissed: (_) => ps.removeFromQueue(i),
                    child: ListTile(
                      leading: Cover(t.art, size: 46),
                      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700, color: now ? cs.primary : null)),
                      subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: ReorderableDragStartListener(
                        index: i,
                        child: Icon(now ? Icons.graphic_eq_rounded : Icons.drag_handle_rounded,
                            color: now ? cs.primary : cs.onSurfaceVariant),
                      ),
                      onTap: () => ps.jumpTo(i),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      ),
    ),
  );
}

String _ago(DateTime at) {
  final m = DateTime.now().difference(at).inMinutes;
  return m < 1 ? 'just now' : '$m min ago';
}

void showHistorySheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) => FutureBuilder<List<PlayEntry>>(
        future: PlayLog.lastHour(),
        builder: (_, snap) {
          final cs = Theme.of(context).colorScheme;
          final list = snap.data ?? const <PlayEntry>[];
          return Column(children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Played in the last hour', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ),
            Expanded(
              child: snap.connectionState != ConnectionState.done
                  ? const Center(child: CircularProgressIndicator())
                  : list.isEmpty
                      ? Center(child: Text('Nothing played yet.', style: TextStyle(color: cs.onSurfaceVariant)))
                      : ListView.builder(
                          controller: controller,
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final e = list[i];
                            return ListTile(
                              leading: Cover(e.track.art, size: 46, radius: 8),
                              title: Text(e.track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('${e.track.artist}  -  ${_ago(e.at)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                              onTap: () {
                                Navigator.pop(sheet);
                                PlayerService.i.play([for (final x in list) x.track], i);
                              },
                            );
                          },
                        ),
            ),
          ]);
        },
      ),
    ),
  );
}
