# Zunely (app)

Android music app by Mohammed Rinshan. Complete Flutter Android project: push to GitHub, build on Codemagic.

## Firebase

1. Add an Android app with package name `com.nw.zunely`.
2. Authentication > Sign-in method > Google > Enable.
3. Put `apiKey`, `appId`, `messagingSenderId`, `projectId` and the Google Web client ID in `lib/core/config.dart`.
4. Firestore Database > Rules: paste `firestore.rules` from the website repo and Publish.
5. Add the SHA-1 and SHA-256 of `nightwalker_keystore` under Project settings > your Android app > Add fingerprint. Without it Google sign-in fails. To read them from a built APK: `keytool -printcert -jarfile app-release.apk`.

## Build

Codemagic > add this repo > choose `codemagic.yaml` > run `zunely-apk`. It uses the free macOS M2 machine and your `nightwalker_keystore`. The APK is in the build artifacts.

## Music sources

JioSaavn (direct from the app, no server) leads for Hindi, Malayalam, Tamil and other Indian languages, with lyrics and radio. Audius, Jamendo and Openverse fill in, and YouTube (youtube_explode_dart) is the search fallback and a separate filter in Search. Jamendo's key goes in `Config.jamendoClientId`. JioSaavn and YouTube songs are stream-only. Each source can be turned off in Settings > Sources.

## Developer links and donate

Links and the UPI ID live in `lib/core/config.dart`. The donate sheet opens the phone's UPI app chooser. The Zunely website link shown in About is read from the admin panel (Website links > Website address).

## Releasing an update

1. Raise `version` in `pubspec.yaml` (for example `1.0.1+2`). The number after `+` must always go up.
2. Build on Codemagic and download the APK.
3. GitHub > Releases > new release > attach the APK > copy the APK's direct link.
4. Admin panel > App update > fill in version name, code, link and changelog > Publish.

Android always asks the user to tap Install once after the update downloads.

## Files

The file `.gitignore` must keep its leading dot.
