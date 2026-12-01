import 'package:firebase_core/firebase_core.dart';

class Config {
  static const firebase = FirebaseOptions(
    apiKey: 'PASTE_API_KEY',
    appId: 'PASTE_APP_ID',
    messagingSenderId: 'PASTE_SENDER_ID',
    projectId: 'PASTE_PROJECT_ID',
    storageBucket: 'PASTE_PROJECT_ID.firebasestorage.app',
  );

  static const googleWebClientId = 'PASTE_WEB_CLIENT_ID.apps.googleusercontent.com';

  static const jamendoClientId = '';

  static const appName = 'Zunely';
  static const creator = 'Mohammed Rinshan';
  static const instagramMain = 'https://www.instagram.com/mohd.rinshann?bqrl=MWg4YW0xdDM1cGt3Ng==';
  static const instagramPersonal = 'https://www.instagram.com/rinsh.aannn?cnvx=MTdzaXVodmkybjNpbw==';
}
