# HANDOFF.md

Shared note between coding agents. Read it before you start. Update it before you stop.

## Current state

- Branch: main.
- Last change: e4d0ed4. Both knees and both elbows are checked now, and the
  flare limit is 65 degrees.
- Last verified: flutter analyze (no issues), flutter test (36 passed), flutter build web --release (ok).
- App served at http://127.0.0.1:8080/ (static server).
- No real-camera test done yet for the two push-up modes.

## Done

- Pose detection + rep counting prototype.
- Upper-body mode when legs are out of view.
- Frozen camera feed fix.
- Hand-still check made forgiving.
- Elbow flare rejection.
- Two modes: Normal push-ups and Knee push-ups.

## Done in the last change

Both form checks used to look at one side only: the arm side the counter
picked. In a side view the far knee hides behind the near leg, so the knee
check switched itself off and knee push-ups counted in Normal mode. The far
arm had the same problem for the elbow flare.

- Knee check now reads both knees and uses the one the model sees best.
  It also skips a knee that is outside the frame and falls back to the image
  points when the 3D points are missing.
- Elbow flare now reads both arms and keeps the wider angle.
- Elbow flare limit is now 65 degrees (was 70). `maxElbowFlare` in
  `lib/rep_counter.dart` is the one knob to tune.
- Flare smoothing now resets when the arms are straight. Before, a wide angle
  from one rep could carry over and spoil the next rep.
- The side panel shows a new "Knees" row in Normal mode: off the floor, on the
  floor, or not in view.

## Next

- User tests both modes with a real camera and reports wrong messages or counts.
- Watch the new "Knees" row. If it says "not in view" while the knees are on
  the floor, the camera needs to move back.
- If good reps are rejected as flared, raise `maxElbowFlare` to 70.
- If wide reps still count, lower it to 60.
- Fix issues the user reports, one by one.

## Open issues

- The knee check needs the knees in the frame. When the legs are out of view the
  app uses upper-body mode and cannot tell a knee push-up from a normal one.
  The new "Knees: not in view" row tells the user to move back.
- The elbow flare needs the 3D body points from the model. There is no image
  fallback for it, because the test skeleton is not a real side view.
- Live camera behavior not verified.

## How to hand off

1. Run flutter analyze and flutter test.
2. Update this file: current state, done, next, open issues.
3. Commit with a clear message.
4. Tell the other agent the commit is ready.
