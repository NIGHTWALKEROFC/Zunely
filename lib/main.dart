import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'app.dart';
import 'core/config.dart';
import 'services/connectivity_service.dart';
import 'services/download_notifier.dart';
import 'services/integrity.dart';
import 'services/player_service.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.nw.zunely.playback',
    androidNotificationChannelName: 'Zunely playback',
    androidNotificationOngoing: true,
  );
  await Firebase.initializeApp(options: Config.firebase);
  await ThemeController.i.load();
  await SettingsService.i.load();
  await ConnectivityService.i.start();
  await DownloadNotifier.init();
  await Integrity.check();
  PlayerService.i.init();
  runApp(const ZunelyApp());
}
