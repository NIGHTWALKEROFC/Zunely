import 'package:flutter/material.dart';
import '../services/history_service.dart';
import '../services/player_service.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<HistoryEntry>? _all;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await HistoryService.load();
    if (mounted) setState(() => _all = list);
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('Your listening history will be removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true) {
      await HistoryService.clear();
      _load();
    }
  }

  String _clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  String _day(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(d.year, d.month, d.day);
    final diff = today.difference(that).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = _all;
    final q = _q.trim().toLowerCase();
    final shown = all == null
        ? <HistoryEntry>[]
        : [
            for (final e in all)
              if (q.isEmpty || e.track.title.toLowerCase().contains(q) || e.track.artist.toLowerCase().contains(q)) e
          ];
    final tracks = [for (final e in shown) e.track];
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (all != null && all.isNotEmpty) IconButton(onPressed: _clear, icon: const Icon(Icons.delete_sweep_outlined)),
        ],
      ),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : all.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('Songs you listen to will show up here.',
                        textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  ),
                )
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextField(
                      onChanged: (v) => setState(() => _q = v),
                      decoration: const InputDecoration(hintText: 'Search your history', prefixIcon: Icon(Icons.search_rounded)),
                    ),
                  ),
                  Expanded(
                    child: shown.isEmpty
                        ? Center(child: Text('No matches', style: TextStyle(color: cs.onSurfaceVariant)))
                        : ListView.builder(
                            itemCount: shown.length + 1,
                            itemBuilder: (_, i) {
                              if (i == 0) {
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 4),
                                  child: Row(children: [
                                    Expanded(child: Text('${shown.length} songs', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
                                    OutlinedButton.icon(
                                      onPressed: () => PlayerService.i.play([...tracks]..shuffle(), 0),
                                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                                      label: const Text('Shuffle'),
                                    ),
                                  ]),
                                );
                              }
                              final n = i - 1;
                              final e = shown[n];
                              final header = n == 0 || _day(shown[n - 1].at) != _day(e.at);
                              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                if (header)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                                    child: Text(_day(e.at), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                  ),
                                Row(children: [
                                  Padding(
                                    padding: const EdgeInsets.only(left: 16),
                                    child: SizedBox(
                                      width: 54,
                                      child: Text(_clock(e.at), style: mono(context, size: 11.5)),
                                    ),
                                  ),
                                  Expanded(child: TrackTile(track: e.track, list: tracks, index: n)),
                                ]),
                              ]);
                            },
                          ),
                  ),
                ]),
    );
  }
}
