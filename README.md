# Push-up Counter (prototype)

A Flutter web prototype for the competitive push-up app. This first version only
has the camera, the pose detection, and the rep counter.

- Counts push-up reps from a live camera feed.
- Checks form while counting: elbow bend, straight body, elbow flare, and
  knee position. It uses the 3D body points so the camera angle matters less.
- Has two modes: Normal push-ups and Knee push-ups.
- Runs in the browser. Video and pose detection stay on the device.
- Works as an installable web app: open it in a phone or desktop browser and
  use "Add to Home Screen" or "Install app".

## Run locally

You need Flutter 3.50.3 or newer and a browser with camera access.

```powershell
flutter pub get
flutter run -d chrome
```

The camera only works on `localhost` or HTTPS.

## Build the web app

```powershell
flutter build web --release --no-web-resources-cdn
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

Then open http://127.0.0.1:8080/.

## Post it on GitHub Pages

The other AI can publish the `build/web` folder to GitHub Pages. If the site is
served from a project path like `https://<user>.github.io/<repo>/`, build with
that path as the base:

```powershell
flutter build web --release --no-web-resources-cdn --base-href /<repo>/
```

If it is served from the root of a user site, omit `--base-href`.

`web/.nojekyll` is included so GitHub Pages serves the build files as they are.

## Android APK

GitHub Actions builds a release APK for every tag that starts with `v` and
attaches it to that GitHub release. You can also run the **Android APK**
workflow by hand from the Actions tab.

```powershell
flutter build apk --release --no-tree-shake-icons
```

The APK needs Android 9 (API 28) or newer. It runs the same pose landmarker on
the phone camera (`lib/live_pose_native.dart`). The app asks for camera
permission when you press **Start camera**. Video stays on the phone. The
back camera is the default; use the camera picker to switch.

## Test

```powershell
flutter analyze
flutter test
```

## Project layout

- `lib/rep_counter.dart`: pure Dart counter rules and form checks.
- `lib/live_pose_web.dart`: web camera and MediaPipe Pose Landmarker.
- `lib/camera_preview_web.dart`: video preview and skeleton overlay.
- `lib/main.dart`: app screen, HUD, mode picker, and form panel.
- `test/rep_counter_test.dart`: tests for the counter rules.

## What comes after this prototype

The long-term goal is a mobile app with ranked 1v1 push-up matches. The planned
stack is Flutter for the phone app, MediaPipe Pose Landmarker on the device,
this rule-based counter, Colyseus for online matches, and Supabase for accounts,
match history, and Elo. See `OWNER_GOAL.md` for the full goal.

## Privacy

Camera frames are processed in the browser for pose detection. The app does not
record or upload video.
