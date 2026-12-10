import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/import_service.dart';
import '../services/shared_playlists.dart';
import '../services/user_service.dart';
import 'playlist_screen.dart';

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

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null) setState(() => _c.text = d!.text!.trim());
  }

  Future<void> _go() async {
    final input = _c.text.trim();
    if (input.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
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
        if (mounted) setState(() {
          _done = d;
          _total = t;
        });
      });
      final id = await UserService.createPlaylistWith(r.name, r.tracks);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported ${r.tracks.length} of ${r.total} songs')));
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: id)));
    } on ImportException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Import')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        Text('Paste a playlist link from another music app, or a Zunely playlist code from a friend.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
        const SizedBox(height: 20),
        TextField(
          controller: _c,
          minLines: 1,
          maxLines: 3,
          enabled: !_busy,
          keyboardType: TextInputType.url,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Link or code',
            suffixIcon: IconButton(onPressed: _busy ? null : _paste, icon: const Icon(Icons.content_paste_rounded)),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy || _c.text.trim().isEmpty ? null : _go,
          child: const Text('Import'),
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
        const SizedBox(height: 28),
        Text('Public playlists work best. Songs that cannot be matched are skipped.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
      ]),
    );
  }
}
