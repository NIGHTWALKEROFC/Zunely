import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config.dart';

class Integrity {
  static const _channel = MethodChannel('zunely/integrity');
  static bool _bad = false;
  static bool _showing = false;
  static Timer? _watch;

  static bool get bad => _bad;

  static Future<void> check() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('state');
      _bad = r == null || r['ok'] != true;
    } catch (_) {
      _bad = true;
    }
  }

  static void watch(BuildContext context) {
    _watch?.cancel();
    _watch = Timer.periodic(const Duration(seconds: 75), (_) async {
      await check();
      if (_bad && context.mounted) warn(context);
    });
    if (_bad) warn(context);
  }

  static void stop() => _watch?.cancel();

  static Future<void> warn(BuildContext context) async {
    if (!_bad || _showing) return;
    _showing = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (d) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('This is not the official Zunely'),
          content: const Text(
              'This copy of the app has been changed or was not signed by the developer, so it may not be safe. Download the original app from the official website.'),
          actions: [
            TextButton(onPressed: () => SystemNavigator.pop(), child: const Text('Close app')),
            FilledButton(
              onPressed: () => launchUrl(Uri.parse(Config.websiteHome), mode: LaunchMode.externalApplication),
              child: const Text('Open official website'),
            ),
          ],
        ),
      ),
    );
    _showing = false;
    if (_bad && context.mounted) warn(context);
  }
}
