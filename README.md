# Push-up Counter

A Flutter push-up app for Android and the web. It counts push-up reps from the
camera with on-device pose detection.

- Counts reps and checks form: elbow bend, straight body, elbow flare, and knee
  position. It uses the 3D body points so the camera angle matters less.
- Has two modes: Normal push-ups and Knee push-ups.
- Runs the same counter on the phone camera (Android 9 or newer) and in the
  browser. Video stays on the device.
- Phone app: email sign-in with Firebase, then a two-step player card form:
  - Unique username (3 to 20 letters, numbers, or underscores, any letter case).
  - Age, gender, weight, height, and max push-ups in one set.
  - The Account card shows the player card and lets the player edit it.
- Phone app: checks GitHub for a newer release when the app starts and when it
  comes back to the foreground. It shows an update dialog with a **Download
  update** button that opens the new APK in the browser.
- Web build: no sign-in and no update prompt. It runs the counter directly and
  works as an installable web app.

## Run locally

You need Flutter 3.50.3 or newer. The web camera needs a browser with camera
access and `localhost` or HTTPS.

```powershell
flutter pub get
flutter run -d chrome
```

## Build the web app

```powershell
flutter build web --release --no-web-resources-cdn
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

Then open http://127.0.0.1:8080/.

For GitHub Pages under a project path, build with the base href:

```powershell
flutter build web --release --no-web-resources-cdn --base-href /pushup-proto/
```

The live site is https://ankit3129.github.io/pushup-proto/. `web/.nojekyll` is
included so GitHub Pages serves the build files as they are.

## Accounts and Firestore rules

The phone app uses Firebase project `push-up-fd8ae` (Android package
`com.example.pushup_proto`).

Firestore stores:

- `users/{uid}`: email, username, age, gender, weight, height, max push-ups,
  Elo (starts at 1000), wins, and losses.
- `usernames/{lowercaseUsername}`: the unique username claim. A Firestore
  transaction checks and claims the name, so two players cannot take the same
  name.

The rules are in `firestore.rules` (with `firebase.json`). Deploy them once
before players sign in:

```powershell
firebase deploy --only firestore:rules --project push-up-fd8ae
```

You can also paste `firestore.rules` into the Firestore **Rules** tab in the
Firebase console and press **Publish**. Without these rules, saving a player
card fails with a permission error.

## Release an update

The phone app reads the latest published GitHub release from
`https://api.github.com/repos/ankit3129/pushup-proto/releases/latest` and
compares its tag (for example `v0.5.1`) with the installed app version from
`pubspec.yaml`.

To ship an update:

1. Raise `version` in `pubspec.yaml` (for example `0.5.1+6`).
2. Commit and push `main`.
3. Push a matching tag: `git tag v0.5.1` then `git push origin v0.5.1`.

The **Android APK** workflow builds `pushup-counter-prototype.apk` and attaches
it to a new GitHub release. Players on an older version get the update dialog
the next time the app starts or resumes. The **Download update** button opens
the APK link in the browser; the player opens the downloaded file to install
it. The **Not now** button closes the dialog for that session.

## Android APK

GitHub Actions builds a release APK for every `v*` tag. You can also run the
**Android APK** workflow by hand from the Actions tab.

```powershell
flutter build apk --release --no-tree-shake-icons
```

The APK needs Android 9 (API 28) or newer. The app asks for camera permission
when you press **Start camera**. The back camera is the default; use the camera
picker to switch. The update dialog needs the `VIEW` https intent query in
`AndroidManifest.xml`, which is already added.

## Test

```powershell
flutter analyze
flutter test
```

## Project layout

- `lib/rep_counter.dart`: pure Dart counter rules and form checks.
- `lib/live_pose_web.dart`: web camera and MediaPipe Pose Landmarker.
- `lib/live_pose_native.dart`: Android camera and pose stream.
- `lib/main.dart`: counter screen, HUD, mode picker, form panel, Account card.
- `lib/account.dart`: Firebase auth, profile loading and saving, profile scope.
- `lib/profile.dart`: pure Dart profile model, validation, and username rules.
- `lib/profile_setup_page.dart`: two-step player card form and live card preview.
- `lib/update_check.dart`: pure Dart version compare and release parsing.
- `lib/update_service.dart`: GitHub release check and update dialog.
- `lib/design.dart`: palette, fonts, and theme for sign-in, player card, and
  update screens.
- `lib/skeleton_painter.dart`: shared skeleton overlay.
- `firestore.rules`: Firestore security rules for `users` and `usernames`.
- `test/rep_counter_test.dart`: 47 counter tests.
- `test/profile_test.dart`: profile and username tests.
- `test/update_check_test.dart`: version and release tests.
- `.github/workflows/android-apk.yml`: APK build and release workflow.
- `.opencode/skills/frontend-design/`: Anthropic frontend-design skill used for
  the sign-in, player card, and update screens.

## Fonts

Barlow and Barlow Condensed are bundled under the SIL Open Font License. See
`assets/fonts/OFL.txt`.

## What comes after this prototype

The long-term goal is a mobile app with ranked 1v1 push-up matches. The next
step is a game server for rooms, matchmaking, 1-minute matches, and Elo
updates. See `OWNER_GOAL.md` for the full goal.

## Privacy

Camera frames are processed on the device for pose detection. The app does not
record or upload video. Profile answers are stored in Firestore for the signed-in
account.
