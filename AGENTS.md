# AGENTS.md

This file gives project facts to any coding agent that works here.
Read this file and HANDOFF.md before you make changes.

## Project

- Name: pushup_proto.
- Type: Flutter app for Android and the web. It counts push-up reps from a camera feed with on-device pose detection.
- Owner is new to coding. Use simple English. Short sentences. Active voice.
- Do fixes one by one in the order the user gives.

## Stack

- Flutter 3.50.3, Dart 3.14.3.
- There is no Android SDK and no Xcode on this machine. Web builds run locally. The Android APK builds on GitHub Actions.
- Dependencies: camera, cloud_firestore, firebase_auth, firebase_core, http, material_ui, mediapipe_vision 0.7.0, package_info_plus, url_launcher, web.
- Pose detection: mediapipe_vision PoseLandmarker in liveStream mode.
- Backend: Firebase project `push-up-fd8ae` (Auth + Firestore). No game server yet.
- UI uses package:material_ui/material_ui.dart. The counter is Material 3 dark. Sign-in, player card, and update screens use the chalk/cobalt theme in `lib/design.dart`.
- Fonts: Barlow (body) and Barlow Condensed (display), bundled in `assets/fonts/` under the SIL Open Font License.
- Colors.white80 does not exist in this SDK.
- `.opencode/skills/frontend-design/` holds the Anthropic frontend-design skill used for the new screens.

## Commands

Run from the project root. Flutter is at C:/Users/ankit/flutter; add it to PATH first.

- Analyze: flutter analyze
- Tests: flutter test
- Build web: flutter build web --release --no-web-resources-cdn
- Serve built app: python -m http.server 8080 --bind 127.0.0.1 --directory build/web
- Open app: http://127.0.0.1:8080/

## Key files

- lib/rep_counter.dart: pure Dart counter logic. PosePoint, PosePoint3D, PushupMode, CounterPhase, CounterTone, RepCounterConfig, OneEuroFilter, angleDegrees, PushupRepCounter, CounterUpdate.
- lib/live_pose_web.dart: web camera + MediaPipe controller. Maps poseWorldLandmarks to PosePoint3D. Has setMode, resetCount, stall detection, camera picker.
- lib/live_pose_native.dart: phone camera (`camera` plugin) + MediaPipe Pose Landmarker live stream. Turns each frame upright, converts YUV420 to RGBA, and passes image + 3D world landmarks to the same counter. Used on Android (dart:io).
- lib/live_pose_stub.dart: fallback stub with setMode.
- lib/main.dart: UI. Mode selector, side panel, message banner, setup panel, Account player card with Edit profile and Check for updates.
- lib/account.dart: Firebase init, AuthGate, SignInPage, loadOrCreateProfile, savePlayerProfile (username transaction), ProfileController, ProfileScope. Accounts and update checks run only on the phone (`!kIsWeb`).
- lib/profile.dart: pure Dart PlayerProfile, ProfileDraft, ProfileGender, validation rules, normalizeUsername. No Firebase imports so tests stay fast.
- lib/profile_setup_page.dart: two-step player card form (username, then age/gender/weight/height/max push-ups) with live cobalt card preview. Used for first sign-in and edit.
- lib/update_check.dart: pure Dart version compare, release JSON parsing, file size and release note helpers.
- lib/update_service.dart: `UpdatePromptHost` checks GitHub latest release on start/resume, shows `UpdateDialog`, opens the APK link. Account card calls manual check through `UpdatePromptScope`.
- lib/design.dart: chalk/cobalt/gold palette, Barlow fonts, `chalkTheme()` and primary button style.
- firestore.rules and firebase.json: rules for `users/{uid}` and unique `usernames/{name}`. Deploy to Firebase before profile saves work.
- lib/skeleton_painter.dart: shared skeleton overlay used by web and phone previews.
- lib/camera_preview_native.dart: `CameraPreview` + skeleton overlay for Android.
- lib/camera_preview_web.dart: video + skeleton painter. Full-body points include knees (25, 26).
- test/rep_counter_test.dart: synthetic pose() and worldPose() helpers, Sim class, 47 tests. worldPose() builds a side-view body in meters: wrist on the floor, shoulder above it, torso along -x, knee height from kneeRatio.
- test/profile_test.dart: username, baseline, and PlayerProfile tests.
- test/update_check_test.dart: version compare, release payload, and display helper tests.
- .github/workflows/android-apk.yml: builds the release APK on GitHub Actions and attaches it to the release for each `v*` tag. Use `workflow_dispatch` to run it by hand. The release is what the in-app update prompt reads.
- android/: Android app shell. `minSdk = 28` (Android 9), because `mediapipe_vision` needs API 28. AndroidManifest has CAMERA permission, the label "Push-up Counter", and a VIEW https query for opening update links. On Android, `lib/live_pose_native.dart` runs the camera + pose counter.

## Features already done

- Pose detection + rep counting.
- Upper-body mode when legs are out of view.
- Frozen camera feed fix.
- Elbow angle uses 3D world points when present, with image points as fallback.
  Hand movement no longer blocks a rep.
- Visibility floor is 0.3, and body points up to 0.2 outside the frame edge are
  still read.
- Elbow flare rejection ("no flaring elbows").
- Two modes: Normal push-ups and Knee push-ups.
  - Normal mode rejects knee push-ups and says knees are on the floor.
  - Normal mode also rejects a bent 3D shoulder-hip-knee line (below
    `kneeStraightAngle`, 160 degrees), because the knee height alone can read
    high when the knee rests on the floor.
  - Knee mode rejects lifted knees at the top.
  - The knee height uses the 3D world points when present. Image points are
    only a fallback, because camera angle can make a lifted knee read low.
- The knee check runs only before the plank starts. Mid-rep the knees are
  ignored, so a hidden or low-reading knee does not warn or block the rep.
- During a rep, a loss of view holds the last message and keeps the phase.
  It shows no warning and waits for the person to come back up. A loss longer
  than 4.0 s cancels the rep in progress.
- Firebase email sign-in on the phone app. Web skips accounts.
- After sign-in, first-time players answer profile questions and get a live
  player card: unique username, age, gender, weight, height, max push-ups.
  Existing old accounts without these answers also see the form.
- The Account card shows the player card (username, Elo, stats, record) and
  opens Edit profile.
- Automatic update prompt on the phone: checks the latest GitHub release on
  start and resume, compares version numbers, shows release notes and a
  Download update button that opens the APK link. Not shown on web.

## Rules for changes

- Edit existing files before you create new ones.
- Run flutter analyze and flutter test after logic changes.
- Do not run broad test suites unless asked.
- Do not commit secrets or .env files.
- Commit before you hand off to the other agent.
- There is no Android SDK on this machine. Do not try a local APK build. Push a `v*` tag or run the Android APK workflow to get an APK.

## Sync between agents

- Only one agent edits files at a time.
- At the start: read HANDOFF.md and git log.
- At the end: update HANDOFF.md, run analyze and tests, then commit with a clear message.
- The other agent pulls or reads the commit before it starts.