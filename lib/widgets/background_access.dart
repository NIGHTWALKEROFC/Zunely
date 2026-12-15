import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'settings_parts.dart';

class BackgroundAccess {
  static const _asked = 'battery_asked';

  static Future<bool> allowed() async {
    try {
      return await Permission.ignoreBatteryOptimizations.isGranted;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> request() async {
    try {
      return (await Permission.ignoreBatteryOptimizations.request()).isGranted;
    } catch (_) {
      return false;
    }
  }

  static Future<void> askForBigBatch(BuildContext context, int songs) async {
    if (songs < 8) return;
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_asked) == true || await allowed()) return;
    await p.setBool(_asked, true);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Keep this download running?'),
        content: const Text(
            'With the screen off, Android may pause a long download. Allowing Zunely to keep running lets it finish. '
            'This is only used while a download is active, and you can turn it off any time in Download settings.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Allow')),
        ],
      ),
    );
    if (ok == true) await request();
  }
}

class BackgroundAccessRow extends StatefulWidget {
  const BackgroundAccessRow({super.key});
  @override
  State<BackgroundAccessRow> createState() => _BackgroundAccessRowState();
}

class _BackgroundAccessRowState extends State<BackgroundAccessRow> with WidgetsBindingObserver {
  bool? _on;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _read();
  }

  Future<void> _read() async {
    final v = await BackgroundAccess.allowed();
    if (mounted) setState(() => _on = v);
  }

  Future<void> _tap() async {
    if (_on == true) {
      final go = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Turn off background access?'),
          content: const Text('Open Android settings, then choose Battery and set Zunely back to Optimised.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Open settings')),
          ],
        ),
      );
      if (go == true) await openAppSettings();
    } else {
      await BackgroundAccess.request();
      await _read();
    }
  }

  @override
  Widget build(BuildContext context) => SettingsRow(
        'Keep long downloads running',
        value: _on == null ? '' : (_on! ? 'Allowed' : 'Off'),
        hint: 'Only needed for big downloads with the screen off. Leave it off to save battery',
        onTap: _tap,
      );
}
