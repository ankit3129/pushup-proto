# AGENTS.md

This file gives project facts to any coding agent that works here.
Read this file and HANDOFF.md before you make changes.

## Project

- Name: pushup_proto.
- Type: Flutter web app. It counts push-up reps from a camera feed with on-device pose detection.
- Owner is new to coding. Use simple English. Short sentences. Active voice.
- Do fixes one by one in the order the user gives.

## Stack

- Flutter 3.50.3, Dart 3.14.3.
- Only web runs. There is no Android SDK and no Xcode.
- Dependencies: material_ui, mediapipe_vision 0.7.0, web.
- Pose detection: mediapipe_vision PoseLandmarker in liveStream mode.
- UI uses package:material_ui/material_ui.dart (Material 3 dark).
- Colors.white80 does not exist in this SDK.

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
- lib/live_pose_stub.dart: non-web stub with setMode.
- lib/main.dart: UI. Mode selector, side panel, message banner, setup panel.
- lib/camera_preview_web.dart: video + skeleton painter. Full-body points include knees (25, 26).
- test/rep_counter_test.dart: synthetic pose() and worldPose() helpers, Sim class, 41 tests.

## Features already done

- Pose detection + rep counting.
- Upper-body mode when legs are out of view.
- Frozen camera feed fix.
- Hand-still check made forgiving.
- Elbow flare rejection ("no flaring elbows").
- Two modes: Normal push-ups and Knee push-ups.
  - Normal mode rejects knee push-ups and says knees are on the floor.
  - Knee mode rejects lifted knees at the top.
  - The knee height uses the 3D world points when present. Image points are
    only a fallback, because camera angle can make a lifted knee read low.

## Rules for changes

- Edit existing files before you create new ones.
- Run flutter analyze and flutter test after logic changes.
- Do not run broad test suites unless asked.
- Do not commit secrets or .env files.
- Commit before you hand off to the other agent.

## Sync between agents

- Only one agent edits files at a time.
- At the start: read HANDOFF.md and git log.
- At the end: update HANDOFF.md, run analyze and tests, then commit with a clear message.
- The other agent pulls or reads the commit before it starts.