import 'package:flutter/material.dart';
import '../services/stats_service.dart';
import '../widgets/common.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<ListeningStats> _f = StatsStore.load();

  Widget _num(BuildContext context, String value, String label) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: cs.primary)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Listening stats'),
        actions: [
          TextButton(
            onPressed: () async {
              await StatsStore.clear();
              setState(() => _f = StatsStore.load());
            },
            child: const Text('Reset'),
          ),
        ],
      ),
      body: FutureBuilder<ListeningStats>(
        future: _f,
        builder: (_, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final st = s.data!;
          if (st.plays == 0) {
            return Center(
              child: Text('Listen to a few songs and your stats will show up here.',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            );
          }
          final minutes = (st.seconds / 60).round();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              _num(context, minutes >= 60 ? '${(minutes / 60).toStringAsFixed(1)} h' : '$minutes min', 'Listened'),
              const SizedBox(width: 12),
              _num(context, '${st.plays}', st.plays == 1 ? 'Song played' : 'Songs played'),
            ]),
            const SizedBox(height: 24),
            const Text('Top artists', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (var i = 0; i < st.topArtists.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text('${i + 1}', style: mono(context, size: 14)),
                title: Text(st.topArtists[i].key, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text(st.topArtists[i].value == 1 ? '1 play' : '${st.topArtists[i].value} plays', style: mono(context)),
              ),
            const SizedBox(height: 16),
            const Text('Top songs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (var i = 0; i < st.topSongs.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text('${i + 1}', style: mono(context, size: 14)),
                title: Text(st.topSongs[i].title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(st.topSongs[i].artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(st.topSongs[i].plays == 1 ? '1 play' : '${st.topSongs[i].plays} plays', style: mono(context)),
              ),
          ]);
        },
      ),
    );
  }
}
