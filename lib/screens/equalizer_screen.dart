import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../widgets/common.dart';

class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});
  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  static const presets = <String, List<double>>{
    'Flat': [0, 0, 0, 0, 0],
    'Bass boost': [0.9, 0.6, 0, -0.1, -0.2],
    'Vocal': [-0.3, 0, 0.6, 0.5, 0],
    'Treble': [-0.2, -0.1, 0, 0.6, 0.9],
    'Rock': [0.6, 0.2, -0.2, 0.3, 0.6],
  };

  late final Future<AndroidEqualizerParameters> _params =
      PlayerService.i.equalizer.parameters.timeout(const Duration(seconds: 3));

  void _save(AndroidEqualizerParameters p) {
    SettingsService.i.setEq(gains: [for (final b in p.bands) b.gain]);
  }

  Future<void> _preset(AndroidEqualizerParameters p, List<double> shape) async {
    final n = p.bands.length;
    for (var i = 0; i < n; i++) {
      final pos = n == 1 ? 0 : (i * (shape.length - 1) / (n - 1)).round();
      await p.bands[i].setGain(shape[pos] * p.maxDecibels * 0.6);
    }
    _save(p);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Equalizer')),
      body: ListenableBuilder(
        listenable: SettingsService.i,
        builder: (_, __) => Column(children: [
          SwitchListTile(
            title: const Text('Enable equalizer', style: TextStyle(fontWeight: FontWeight.w600)),
            value: SettingsService.i.eqEnabled,
            onChanged: (v) async {
              await SettingsService.i.setEq(enabled: v);
              PlayerService.i.applyEqualizer();
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<AndroidEqualizerParameters>(
              future: _params,
              builder: (_, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError || !snap.hasData) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Play a song first, then come back to adjust the bands.',
                          textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                    ),
                  );
                }
                final p = snap.data!;
                return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in presets.entries)
                      ActionChip(label: Text(e.key), onPressed: () => _preset(p, e.value)),
                  ]),
                  const SizedBox(height: 16),
                  for (final b in p.bands)
                    StreamBuilder<double>(
                      stream: b.gainStream,
                      initialData: b.gain,
                      builder: (_, g) => Row(children: [
                        SizedBox(
                          width: 70,
                          child: Text(
                            b.centerFrequency >= 1000
                                ? '${(b.centerFrequency / 1000).toStringAsFixed(b.centerFrequency % 1000 == 0 ? 0 : 1)} kHz'
                                : '${b.centerFrequency.round()} Hz',
                            style: mono(context),
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            min: p.minDecibels,
                            max: p.maxDecibels,
                            value: (g.data ?? 0.0).clamp(p.minDecibels, p.maxDecibels).toDouble(),
                            onChanged: b.setGain,
                            onChangeEnd: (_) => _save(p),
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text('${(g.data ?? 0).toStringAsFixed(0)} dB', textAlign: TextAlign.right, style: mono(context)),
                        ),
                      ]),
                    ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
