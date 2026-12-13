import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'services/account.dart';
import 'services/local_data.dart';
import 'services/user_service.dart';
import 'theme/app_theme.dart';

class ZunelyApp extends StatelessWidget {
  const ZunelyApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ThemeController.i,
        builder: (_, __) => MaterialApp(
          title: 'Zunely',
          debugShowCheckedModeBanner: false,
          themeMode: ThemeController.i.mode,
          theme: buildTheme(false, ThemeController.i.accent),
          darkTheme: buildTheme(true, ThemeController.i.accent),
          home: const Gate(),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final theme = Theme.of(context);
            final dark = theme.brightness == Brightness.dark;
            SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarContrastEnforced: false,
              statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
              systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            ));
            final bottom = mq.viewInsets.bottom > 0 ? 0.0 : mq.viewPadding.bottom;
            return ColoredBox(
              color: theme.scaffoldBackgroundColor,
              child: Padding(
                padding: EdgeInsets.only(bottom: bottom),
                child: MediaQuery(
                  data: mq.copyWith(
                    padding: mq.padding.copyWith(bottom: 0),
                    viewPadding: mq.viewPadding.copyWith(bottom: 0),
                  ),
                  child: child!,
                ),
              ),
            );
          },
        ),
      );
}

class Gate extends StatelessWidget {
  const Gate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (_, s) {
          if (s.connectionState == ConnectionState.waiting) return const _Splash();
          if (s.data == null) return const LoginScreen();
          return SignedIn(key: ValueKey(s.data!.uid));
        },
      );
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class SignedIn extends StatefulWidget {
  const SignedIn({super.key});
  @override
  State<SignedIn> createState() => _SignedInState();
}

class _SignedInState extends State<SignedIn> with WidgetsBindingObserver {
  late final Future<void> _ready = _start();

  bool _knownDone = false;

  Future<void> _start() async {
    await LocalData.activate(UserService.user.uid);
    final p = await SharedPreferences.getInstance();
    _knownDone = p.getBool(Account.key('onboarded')) ?? false;
    UserService.ensure();
  }

  Future<void> _remember(bool done) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(Account.key('onboarded'), done);
  }

  Timer? _beat;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _beat = Timer.periodic(const Duration(minutes: 10), (_) => UserService.touch());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) UserService.touch();
  }

  @override
  void dispose() {
    _beat?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _ready,
        builder: (_, f) {
          if (f.connectionState != ConnectionState.done) return const _Splash();
          return StreamBuilder(
            stream: UserService.doc.snapshots(),
            builder: (_, s) {
              if (!s.hasData) return _knownDone ? const Shell() : const _Splash();
              final done = s.data!.data()?['onboarded'] == true;
              if (done != _knownDone) {
                _knownDone = done;
                _remember(done);
              }
              return done ? const Shell() : const OnboardingScreen();
            },
          );
        },
      );
}
