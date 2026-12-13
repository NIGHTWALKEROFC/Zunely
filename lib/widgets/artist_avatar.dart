import 'dart:async';
import 'package:flutter/material.dart';
import '../services/saavn_api.dart';

class ArtistImages {
  static final Map<String, String> _found = {};
  static final Map<String, Future<String>> _pending = {};
  static final List<Completer<void>> _waiting = [];
  static int _active = 0;

  static String key(String name) => name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static bool usable(String url) => url.isNotEmpty && !url.contains('default') && !url.contains('placeholder');

  static String? cached(String name) => _found[key(name)];

  static Future<void> _slot() async {
    if (_active < 3) {
      _active++;
      return;
    }
    final c = Completer<void>();
    _waiting.add(c);
    await c.future;
  }

  static void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete();
    } else {
      _active--;
    }
  }

  static Future<String> resolve(String name) {
    final k = key(name);
    final hit = _found[k];
    if (hit != null) return Future.value(hit);
    return _pending.putIfAbsent(k, () async {
      await _slot();
      try {
        final list = await SaavnApi.searchArtists(name).timeout(const Duration(seconds: 10));
        final exact = list.where((a) => key(a.name) == k && usable(a.picture)).firstOrNull;
        final any = list.where((a) => usable(a.picture)).firstOrNull;
        final url = (exact ?? any)?.picture ?? '';
        if (url.isNotEmpty) _found[k] = url;
        return url;
      } catch (_) {
        return '';
      } finally {
        _release();
        _pending.remove(k);
      }
    });
  }
}

class ArtistAvatar extends StatefulWidget {
  final String name;
  final String url;
  final double size;
  const ArtistAvatar({super.key, required this.name, required this.url, required this.size});

  @override
  State<ArtistAvatar> createState() => _ArtistAvatarState();
}

class _ArtistAvatarState extends State<ArtistAvatar> {
  String? _url;
  bool _triedSmall = false;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ArtistAvatar old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.name != widget.name) {
      _triedSmall = false;
      _start();
    }
  }

  void _start() {
    if (ArtistImages.usable(widget.url)) {
      _url = widget.url;
      return;
    }
    _url = ArtistImages.cached(widget.name);
    if (_url == null) _resolve();
  }

  Future<void> _resolve() async {
    if (_resolving || widget.name.isEmpty) return;
    _resolving = true;
    final u = await ArtistImages.resolve(widget.name);
    _resolving = false;
    if (mounted && u.isNotEmpty) setState(() => _url = u);
  }

  void _failed() {
    if (!mounted) return;
    final u = _url ?? '';
    if (!_triedSmall && u.contains('500x500')) {
      _triedSmall = true;
      setState(() => _url = u.replaceFirst('500x500', '150x150'));
      return;
    }
    if (!_resolving && ArtistImages.cached(widget.name) == null) {
      _url = null;
      _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: widget.size,
      height: widget.size,
      color: cs.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Text(
        widget.name.isEmpty ? '' : widget.name.trim().characters.first.toUpperCase(),
        style: TextStyle(fontSize: widget.size * 0.34, fontWeight: FontWeight.w800, color: cs.onSurfaceVariant),
      ),
    );
    final url = _url;
    return ClipOval(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: url == null || url.isEmpty
            ? placeholder
            : Image.network(
                url,
                key: ValueKey(url),
                width: widget.size,
                height: widget.size,
                fit: BoxFit.cover,
                cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(context)).round().clamp(80, 480),
                filterQuality: FilterQuality.low,
                frameBuilder: (_, child, frame, sync) => sync
                    ? child
                    : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 220), child: child),
                errorBuilder: (_, __, ___) {
                  WidgetsBinding.instance.addPostFrameCallback((_) => _failed());
                  return placeholder;
                },
              ),
      ),
    );
  }
}
