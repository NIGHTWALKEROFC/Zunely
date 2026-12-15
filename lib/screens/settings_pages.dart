import 'package:flutter/material.dart';
import '../core/legal_text.dart';
import '../services/history_service.dart';
import '../services/settings_service.dart';
import '../services/stats_service.dart';
import '../services/taste_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/choice_sheet.dart';
import '../widgets/settings_parts.dart';
import '../widgets/track_actions.dart';
import '../services/player_service.dart';
import 'car_screen.dart';
import 'equalizer_screen.dart';
import 'legal_screen.dart';
import 'onboarding_screen.dart';
import '../widgets/toast.dart';

Future<bool?> _confirm(BuildContext context, String title, String body, String action) => showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(action)),
        ],
      ),
    );

void _snack(BuildContext context, String text) => ScaffoldMessenger.of(context).toast(SnackBar(content: Text(text)));

class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = UserService.user;
    return StreamBuilder(
      stream: UserService.doc.snapshots(),
      builder: (_, snap) {
        final name = '${snap.data?.data()?['name'] ?? ''}';
        return SettingsPage(title: 'Account', children: [
          SettingsGroup(children: [
            SettingsRow('Name', value: name.isEmpty ? 'Listener' : name, onTap: () async {
              final next = await askName(context, title: 'Your name', initial: name, hint: 'Name', action: 'Save');
              if (next != null) await UserService.doc.update({'name': next});
            }),
            SettingsRow('Email', value: u.email ?? ''),
            SettingsRow('Your taste', hint: 'Languages, genres and artists', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen(editing: true)))),
          ]),
          SettingsGroup(title: 'Session', children: [
            SettingsRow('Log out', onTap: () async {
              final ok = await _confirm(context, 'Log out?', 'Your data stays saved. Sign back in anytime to pick up where you left off.', 'Log out');
              if (ok != true) return;
              await AuthService.signOut();
              if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
            }),
          ]),
          SettingsGroup(title: 'Danger zone', children: [
            SettingsRow('Delete account', color: cs.error, hint: 'Removes your profile, liked songs, playlists and backup', onTap: () async {
              final ok = await _confirm(
                  context,
                  'Delete account?',
                  'This removes your profile, liked songs, playlists and backup from Zunely, and clears what this account saved on this phone. It cannot be undone. You will be asked to confirm with Google.',
                  'Delete');
              if (ok != true) return;
              try {
                final done = await AuthService.deleteAccount();
                if (done && context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
              } catch (_) {
                if (context.mounted) _snack(context, 'Could not delete the account. Try again.');
              }
            }),
          ]),
        ]);
      },
    );
  }
}

class PlaybackSettingsScreen extends StatelessWidget {
  const PlaybackSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: SettingsService.i,
        builder: (_, __) {
          final s = SettingsService.i;
          const loud = ['Off', 'Light', 'Medium', 'Strong'];
          return SettingsPage(title: 'Playback', children: [
            SettingsGroup(title: 'Quality', children: [
              SettingsRow(
                'Audio quality',
                value: SettingsService.qualityNames[s.quality],
                onTap: () => showChoiceSheet(
                  context,
                  title: 'Audio quality',
                  labels: SettingsService.qualityNames,
                  hints: [for (var i = 0; i < SettingsService.qualityNames.length; i++) i == 0 ? 'Matches your connection' : '${SettingsService.qualityRates[i]} kbps'],
                  selected: s.quality,
                  onPick: s.setQuality,
                ),
              ),
              SettingsSwitch('Data saver', s.dataSaver, s.setDataSaver, hint: 'Lower quality on mobile data'),
            ]),
            SettingsGroup(title: 'Listening', children: [
              SettingsSwitch('Autoplay', s.autoplay, s.setAutoplay, hint: 'Keep playing similar songs when the queue ends'),
              SettingsRow(
                'Crossfade',
                value: s.crossfade == 0 ? 'Off' : '${s.crossfade} s',
                onTap: () => showChoiceSheet(
                  context,
                  title: 'Crossfade',
                  labels: const ['Off', '3 seconds', '6 seconds', '9 seconds', '12 seconds'],
                  selected: s.crossfade ~/ 3,
                  onPick: (i) => s.setCrossfade(i * 3),
                ),
              ),
              SettingsSwitch('Crossfade only between different albums', s.albumFadeOnly, s.setAlbumFadeOnly,
                  hint: 'Songs from the same album and live sets play gapless'),
              SettingsRow(
                'Loudness boost',
                value: loud[s.loudness],
                hint: 'Makes quiet songs fuller without changing the volume slider',
                onTap: () => showChoiceSheet(
                  context,
                  title: 'Loudness boost',
                  labels: loud,
                  hints: const ['No change', '+2 dB', '+4 dB', '+6 dB'],
                  selected: s.loudness,
                  onPick: (i) async {
                    await s.setLoudness(i);
                    PlayerService.i.applySettings();
                  },
                ),
              ),
              SettingsRow('Equalizer', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EqualizerScreen()))),
            ]),
          ]);
        },
      );
}

class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([ThemeController.i, SettingsService.i]),
      builder: (_, __) {
        final s = SettingsService.i;
        return SettingsPage(title: 'Appearance', children: [
          SettingsGroup(title: 'Theme', children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ],
                  selected: {ThemeController.i.mode},
                  onSelectionChanged: (x) => ThemeController.i.set(x.first),
                ),
              ),
            ),
          ]),
          SettingsGroup(title: 'Accent colour', children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(spacing: 14, runSpacing: 14, children: [
                for (var i = 0; i < accents.length; i++)
                  GestureDetector(
                    onTap: () => ThemeController.i.setAccent(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accents.values.elementAt(i),
                        shape: BoxShape.circle,
                        border: Border.all(color: ThemeController.i.accentIndex == i ? cs.onSurface : Colors.transparent, width: 2.4),
                      ),
                      child: ThemeController.i.accentIndex == i ? const Icon(Icons.check_rounded, size: 20, color: Colors.white) : null,
                    ),
                  ),
              ]),
            ),
          ]),
          SettingsGroup(title: 'Home', children: [
            SettingsSwitch('Time of day mixes', s.timeMixes, s.setTimeMixes, hint: 'Calm mornings, energetic afternoons, relaxed nights'),
            SettingsSwitch('Auto-scroll trending', s.autoSlide, s.setAutoSlide),
          ]),
        ]);
      },
    );
  }
}

class PrivacySettingsScreen extends StatelessWidget {
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(title: 'Privacy and data', children: [
        SettingsGroup(title: 'On this phone', children: [
          SettingsRow('Clear listening history', hint: 'History, stats and what Zunely learned about your taste', onTap: () async {
            final ok = await _confirm(context, 'Clear listening history?', 'This removes your history, stats and learned taste from this phone.', 'Clear');
            if (ok != true) return;
            await RecentStore.clear();
            await StatsStore.clear();
            await HistoryService.clear();
            await TasteService.i.clear();
            if (context.mounted) _snack(context, 'Listening history cleared');
          }),
          SettingsRow('Clear search history', onTap: () async {
            await SearchHistory.clear();
            if (context.mounted) _snack(context, 'Search history cleared');
          }),
        ]),
        SettingsGroup(title: 'Policies', children: [
          SettingsRow('Privacy policy', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(title: 'Privacy policy', body: Legal.privacy)))),
          SettingsRow('Terms of use', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(title: 'Terms of use', body: Legal.terms)))),
          SettingsRow('Copyright policy', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(title: 'Copyright policy', body: Legal.copyright)))),
        ]),
      ]);
}

class CarSettingsScreen extends StatelessWidget {
  const CarSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: SettingsService.i,
        builder: (_, __) {
          final s = SettingsService.i;
          return SettingsPage(title: 'Car and Bluetooth', children: [
            SettingsGroup(title: 'Connection', children: [
              SettingsSwitch('Play when a car or Bluetooth device connects', s.carAutoPlay, s.setCarAutoPlay,
                  hint: 'Continues your last queue a moment after connecting'),
              SettingsSwitch('Pause when it disconnects', s.carAutoPause, s.setCarAutoPause,
                  hint: 'Stops the music when you turn the car off or remove your earbuds'),
            ]),
            SettingsGroup(title: 'Driving', children: [
              SettingsRow('Car mode', hint: 'Large controls that are easy to use on the road',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CarScreen()))),
            ]),
            SettingsGroup(title: 'Android Auto', children: [
              const SettingsRow('Song, artist and artwork show on the car display. Play, pause, next, previous and seek work from the steering wheel and the screen.'),
            ]),
          ]);
        },
      );
}
