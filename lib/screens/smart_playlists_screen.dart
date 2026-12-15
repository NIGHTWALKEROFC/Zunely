import 'package:flutter/material.dart';
import '../services/smart_playlists.dart';
import '../services/user_service.dart';
import 'playlist_screen.dart';
import '../widgets/toast.dart';

const _fields = {
  'artist': 'Artist',
  'title': 'Title',
  'plays': 'Times played',
  'days': 'Days since played',
  'liked': 'Liked',
  'minutes': 'Length (minutes)',
};

const _textOps = {'contains': 'contains', 'notcontains': 'does not contain', 'is': 'is', 'isnot': 'is not', 'starts': 'starts with'};
const _numOps = {'gte': 'at least', 'lte': 'at most', 'eq': 'exactly'};
const _orders = {
  'most': 'Most played',
  'recent': 'Recently played',
  'oldest': 'Not played for longest',
  'az': 'A to Z',
  'shuffle': 'Shuffle',
};

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

String _every(int d) => d == 0 ? 'Updates when you refresh' : d == 1 ? 'Updates daily' : 'Updates weekly';

class SmartPlaylistsScreen extends StatelessWidget {
  const SmartPlaylistsScreen({super.key});

  Future<void> _preset(BuildContext context, SmartSpec spec) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final id = await SmartPlaylists.save(spec);
    if (id == null) {
      messenger.toast(const SnackBar(content: Text('Play and like a few songs first, then try again.')));
      return;
    }
    nav.push(MaterialPageRoute(builder: (_) => PlaylistScreen(id: id)));
  }

  Widget _presetCard(BuildContext context, IconData icon, String title, String sub, SmartSpec Function() make) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cs.outlineVariant)),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: cs.primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: cs.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(sub),
        trailing: const Icon(Icons.add_rounded),
        onTap: () => _preset(context, make()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Smart playlists')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SmartEditorScreen())),
        icon: const Icon(Icons.tune_rounded),
        label: const Text('Create your own'),
      ),
      body: ValueListenableBuilder<List<SmartSpec>>(
        valueListenable: SmartPlaylists.specs,
        builder: (_, list, __) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
          Text('Playlists that keep themselves up to date from the rules you set.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          const SizedBox(height: 18),
          const Text('Quick start', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          _presetCard(
            context,
            Icons.trending_up_rounded,
            'My top songs',
            'Your most played songs',
            () => SmartSpec(id: _id(), name: 'My top songs', sources: ['liked', 'played'], order: 'most', max: 50),
          ),
          _presetCard(
            context,
            Icons.history_toggle_off_rounded,
            'Rediscover',
            'Liked songs you have not played in a month',
            () => SmartSpec(
              id: _id(),
              name: 'Rediscover',
              sources: ['liked'],
              groups: [SmartGroup([SmartRule('days', 'gte', '30')])],
              order: 'oldest',
              max: 50,
            ),
          ),
          _presetCard(
            context,
            Icons.repeat_rounded,
            'On repeat',
            'Songs you keep coming back to',
            () => SmartSpec(
              id: _id(),
              name: 'On repeat',
              sources: ['played'],
              groups: [SmartGroup([SmartRule('plays', 'gte', '3'), SmartRule('days', 'lte', '14')])],
              order: 'most',
              max: 30,
              everyDays: 1,
            ),
          ),
          if (list.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text('Your smart playlists', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final s in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.auto_awesome_rounded, color: cs.primary),
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_every(s.everyDays)),
                onTap: s.playlistId.isEmpty
                    ? null
                    : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: s.playlistId))),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'refresh') {
                      await SmartPlaylists.save(s);
                    } else if (v == 'edit') {
                      if (context.mounted) {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => SmartEditorScreen(spec: s)));
                      }
                    } else {
                      await SmartPlaylists.remove(s.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'refresh', child: Text('Refresh now')),
                    PopupMenuItem(value: 'edit', child: Text('Edit rules')),
                    PopupMenuItem(value: 'remove', child: Text('Stop updating')),
                  ],
                ),
              ),
          ],
        ]),
      ),
    );
  }
}

class SmartEditorScreen extends StatefulWidget {
  final SmartSpec? spec;
  const SmartEditorScreen({super.key, this.spec});
  @override
  State<SmartEditorScreen> createState() => _SmartEditorScreenState();
}

class _SmartEditorScreenState extends State<SmartEditorScreen> {
  late final SmartSpec spec = widget.spec ??
      SmartSpec(id: _id(), name: '', sources: ['liked', 'played'], groups: [SmartGroup([SmartRule('plays', 'gte', '1')])]);
  late final _name = TextEditingController(text: spec.name);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    UserService.doc.get().then((d) {
      final m = d.data() ?? {};
      spec.languages = List<String>.from(m['languages'] ?? []);
      spec.genres = List<String>.from(m['genres'] ?? []);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Give your playlist a name')));
      return;
    }
    if (spec.sources.isEmpty) {
      ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Pick where songs should come from')));
      return;
    }
    spec.name = name;
    setState(() => _busy = true);
    final id = await SmartPlaylists.save(spec);
    if (!mounted) return;
    setState(() => _busy = false);
    if (id == null) {
      ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('No songs match these rules yet')));
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: id)));
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _chip(String label, bool on, VoidCallback tap) {
    final cs = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: on,
      showCheckmark: false,
      labelStyle: TextStyle(fontWeight: FontWeight.w700, color: on ? cs.onPrimary : cs.onSurface),
      onSelected: (_) => tap(),
    );
  }

  Widget _ruleRow(SmartGroup g, SmartRule r) {
    final isText = r.field == 'artist' || r.field == 'title';
    final isBool = r.field == 'liked';
    final ops = isText ? _textOps : _numOps;
    if (!isText && !isBool && !_numOps.containsKey(r.op)) r.op = 'gte';
    if (isText && !_textOps.containsKey(r.op)) r.op = 'contains';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(
          flex: 5,
          child: DropdownButton<String>(
            isExpanded: true,
            value: r.field,
            underline: const SizedBox(),
            items: [for (final e in _fields.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() {
              r.field = v!;
              r.value = v == 'liked' ? 'yes' : '';
            }),
          ),
        ),
        const SizedBox(width: 6),
        if (!isBool)
          Expanded(
            flex: 5,
            child: DropdownButton<String>(
              isExpanded: true,
              value: r.op,
              underline: const SizedBox(),
              items: [for (final e in ops.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => r.op = v!),
            ),
          ),
        const SizedBox(width: 6),
        Expanded(
          flex: 4,
          child: isBool
              ? DropdownButton<String>(
                  isExpanded: true,
                  value: r.value == 'no' ? 'no' : 'yes',
                  underline: const SizedBox(),
                  items: const [DropdownMenuItem(value: 'yes', child: Text('Yes')), DropdownMenuItem(value: 'no', child: Text('No'))],
                  onChanged: (v) => setState(() => r.value = v!),
                )
              : TextFormField(
                  key: ValueKey('${identityHashCode(r)}-${r.field}'),
                  initialValue: r.value,
                  keyboardType: isText ? TextInputType.text : TextInputType.number,
                  onChanged: (v) => r.value = v,
                  decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                ),
        ),
        IconButton(
          onPressed: () => setState(() {
            g.rules.remove(r);
            if (g.rules.isEmpty) spec.groups.remove(g);
          }),
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.spec == null ? 'New smart playlist' : 'Edit smart playlist')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 120), children: [
        _head('Name'),
        TextField(controller: _name, maxLength: 60, decoration: const InputDecoration(hintText: 'My smart playlist', counterText: '')),
        _head('Songs come from'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in const {'liked': 'Liked songs', 'played': 'Played songs', 'discover': 'New for me'}.entries)
            _chip(e.value, spec.sources.contains(e.key), () => setState(() {
                  spec.sources = spec.sources.contains(e.key)
                      ? [for (final s in spec.sources) if (s != e.key) s]
                      : [...spec.sources, e.key];
                })),
        ]),
        _head('Rules'),
        Text('A song is included when it matches every rule in a set. Add another set to include songs that match either.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13, height: 1.4)),
        const SizedBox(height: 10),
        for (var i = 0; i < spec.groups.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('OR', style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary, letterSpacing: 1.4)),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cs.outlineVariant)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final r in spec.groups[i].rules) _ruleRow(spec.groups[i], r),
              TextButton.icon(
                onPressed: () => setState(() => spec.groups[i].rules.add(SmartRule('plays', 'gte', '1'))),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add rule'),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => setState(() => spec.groups.add(SmartGroup([SmartRule('plays', 'gte', '1')]))),
          icon: const Icon(Icons.add_rounded),
          label: Text(spec.groups.isEmpty ? 'Add a rule' : 'Add another set'),
        ),
        _head('Order'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in _orders.entries) _chip(e.value, spec.order == e.key, () => setState(() => spec.order = e.key)),
        ]),
        _head('Songs'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in const [25, 50, 100]) _chip('$n', spec.max == n, () => setState(() => spec.max = n)),
        ]),
        _head('Update'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in const {0: 'Manually', 1: 'Daily', 7: 'Weekly'}.entries)
            _chip(e.value, spec.everyDays == e.key, () => setState(() => spec.everyDays = e.key)),
        ]),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: cs.onPrimary))
                : const Text('Save'),
          ),
        ),
      ),
    );
  }
}
