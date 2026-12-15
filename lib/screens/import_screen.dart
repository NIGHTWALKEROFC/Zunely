import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/collab_service.dart';
import '../services/import_service.dart';
import '../widgets/playlist_actions.dart';
import '../services/shared_playlists.dart';
import '../services/user_service.dart';
import '../widgets/import_help.dart';
import '../widgets/keycap.dart';
import '../widgets/toast.dart';

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});
  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final _c = TextEditingController();
  bool _busy = false;
  int _done = 0;
  int _total = 0;
  String? _error;
  String _before = '';

  ImportSource get _source => ImportService.detect(_c.text);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final text = d?.text?.trim() ?? '';
    if (text.isEmpty) return;
    setState(() {
      _c.text = text;
      _before = text;
    });
    if (ImportService.isSupported(text) || SharedPlaylists.parse(text) != null || CollabService.parse(text) != null) _go();
  }

  void _changed(String v) {
    final jumped = v.length - _before.length > 12;
    _before = v;
    setState(() {});
    if (jumped && !_busy && (ImportService.isSupported(v) || SharedPlaylists.parse(v) != null || CollabService.parse(v) != null)) _go();
  }

  Future<void> _go() async {
    final input = _c.text.trim();
    if (input.isEmpty || _busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final collab = ImportService.isSupported(input) ? null : CollabService.parse(input);
    if (collab != null) {
      await joinCollabFlow(context, collab.id, collab.token);
      return;
    }
    final shared = ImportService.isSupported(input) ? null : SharedPlaylists.parse(input);
    if (shared != null) {
      await SharedPlaylists.open(context, shared);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _done = 0;
      _total = 0;
    });
    try {
      final r = await ImportService.run(input, (d, t) {
        if (mounted) {
          setState(() {
            _done = d;
            _total = t;
          });
        }
      });
      await UserService.createPlaylistWith(r.name, r.tracks);
      if (!mounted) return;
      final missing = r.missing;
      final text = missing == 0
          ? 'All ${r.tracks.length} songs imported from ${r.source}'
          : '${r.tracks.length - missing} songs imported from ${r.source}, $missing unavailable';
      ScaffoldMessenger.of(context).toast(SnackBar(content: Text(text)));
      Navigator.pop(context, true);
      return;
    } on ImportException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Check your connection and try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final source = _source;
    final label = ImportService.label(source);
    return Scaffold(
      appBar: AppBar(title: const Text('Import a playlist')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        EnterStagger(
          index: 0,
          child: Text('Paste any playlist link. Zunely works out which app it came from.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.45, fontSize: 15)),
        ),
        const SizedBox(height: 20),
        EnterStagger(
          index: 1,
          child: TextField(
            controller: _c,
            minLines: 1,
            maxLines: 3,
            enabled: !_busy,
            keyboardType: TextInputType.url,
            onChanged: _changed,
            decoration: InputDecoration(
              hintText: 'Playlist link or Zunely code',
              suffixIcon: IconButton(onPressed: _busy ? null : _paste, icon: const Icon(Icons.content_paste_rounded)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: label.isEmpty
              ? const SizedBox(key: ValueKey('none'), height: 28)
              : Align(
                  key: ValueKey(label),
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: cs.primary.withOpacity(0.14), borderRadius: BorderRadius.circular(10)),
                    child: Text('Detected: $label', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                ),
        ),
        const SizedBox(height: 18),
        EnterStagger(
          index: 2,
          child: Keycap(
            accent: true,
            height: 54,
            radius: 18,
            onTap: _busy || _c.text.trim().isEmpty ? null : _go,
            child: _busy
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: cs.onPrimary))
                : const Text('Import', style: TextStyle(fontSize: 16)),
          ),
        ),
        if (_busy) ...[
          const SizedBox(height: 26),
          LinearProgressIndicator(value: _total > 0 ? _done / _total : null, minHeight: 6, borderRadius: BorderRadius.circular(3)),
          const SizedBox(height: 10),
          Text(_total > 0 ? 'Matching songs $_done of $_total' : 'Reading playlist',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        ],
        if (_error != null) ...[
          const SizedBox(height: 22),
          Text(_error!, style: TextStyle(color: cs.error, height: 1.4)),
        ],
        const SizedBox(height: 30),
        Text('Works with', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in const ['Spotify', 'YouTube Music', 'YouTube', 'JioSaavn', 'Deezer', 'Apple Music'])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(10)),
              child: Text(n, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
        ]),
        const SizedBox(height: 18),
        Text('The playlist must be public. Songs that cannot be matched are shown as unavailable.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => showImportHelp(context),
            icon: const Icon(Icons.help_outline_rounded, size: 20),
            label: const Text('Need help?'),
          ),
        ),
      ]),
    );
  }
}
