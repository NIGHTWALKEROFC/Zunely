import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'app.dart';
import 'core/config.dart';
import 'services/player_service.dart';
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
  PlayerService.i.init();
  runApp(const ZunelyApp());
}
