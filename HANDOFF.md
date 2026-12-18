# HANDOFF.md

Shared note between coding agents. Read it before you start. Update it before you stop.

## Current state

- Branch: main.
- Long-term goal: a mobile competitive app with Elo matchmaking and
  1-minute push-up matches. See OWNER_GOAL.md.
- Last change: fixed Normal mode blocking good reps with lifted knees. The
  knee height now uses the 3D world points when present, and the knee-on-floor
  threshold is 0.07.
- Latest counter tuning: knee-on-floor threshold 0.07. The knee height now
  uses the 3D world points when present, because the image points can read a
  lifted knee as low from a side or floor camera. Normal mode checks the knees
  at the top and ignores hidden knees during the descent.
- Last verified: flutter analyze (no issues), flutter test (41 passed). The
  web build was not rerun for this change.
- App served at http://127.0.0.1:8080/ (static server).
- No real-camera test done yet for the two push-up modes.

## Done

- Pose detection + rep counting prototype.
- Upper-body mode when legs are out of view (Knee push-ups only now).
- Frozen camera feed fix.
- Hand-still check made forgiving.
- Elbow flare rejection.
- Two modes: Normal push-ups and Knee push-ups.
- Both knees and both elbows are read.
- Knee check, hand check, and elbow check loosened for real-camera noise.
- Knees are checked at the top. If the upper body hides them while going down,
  the rep still counts.

## Done in the last change

Fixed a real-camera report: Normal mode rejected reps and said the knees were
on the floor, even when the knees were lifted.

- Root cause: the knee check took the lower of the 3D reading and the image
  reading. A side or floor camera can make a lifted knee sit at the same image
  height as the hand, so the image reading was low and blocked the rep.
- `_kneeLift` now uses the 3D world points first. It uses the image points
  only when the 3D points are missing.
- `kneeOnFloorRatio` lowered from 0.10 to 0.07 for more room for pose noise.
- New test: lifted knees count when the image height reads low.
- Note for the mobile app: rebuild the APK with this code. The old APK still
  has the bug.

## Done in the change before that

Made the web prototype feel and install like an app, with no new features
beyond the camera and counter.

- New app icon and favicon (dark tile with a lime dumbbell) for all PWA sizes.
- Updated `web/manifest.json`: app name, dark theme colors, standalone display,
  any orientation, fitness category.
- Updated `web/index.html`: app meta tags, full-screen mobile web app settings,
  dark page background, no tap highlight.
- Added a live rep HUD on top of the camera video so the count and phase are
  always visible on a phone without scrolling.
- Added `web/.nojekyll` for GitHub Pages.
- Rewrote `README.md`: what it does, run, build, deploy on GitHub Pages with
  the right `--base-href`, test, privacy, and the mobile Elo plan.
- Bumped pubspec version to 0.1.0+1.

## Done two changes ago

On a real camera the upper body hides the knees while going down. The counter
saw the knees at the top, then lost them mid-rep, warned "move back", and did
not count the rep.

- The knee check now latches when the plank top passes with the knees in view
  and off the floor (`_kneesGoodAtTop` in `lib/rep_counter.dart`).
- Once latched, knees that disappear mid-rep are ignored, so the rep counts.
- The latch clears after each rep, on reset, on mode switch, and on a long loss
  of view. The top check still needs the knees in view.
- Seen knee mistakes (knees on the floor in Normal mode, lifted knees in Knee
  mode) still block the rep at any time.
- The "How it counts" text now says the knees are checked at the top and may
  hide while lowering.
- New test: knees hide during the descent, rep still counts.

## Done in the change before that

The earlier round was too strict on a real camera. These changes loosen it:

- Knee reading now uses both the 3D points and the image points and takes the
  smaller lift value. A knee on the floor reads low from either source.
  (Changed later: the 3D points now win, because the image value can read a
  lifted knee as low.)
- Knee confidence gate lowered to 0.15 (`minKneeVisibility`) and knees just
  outside the frame edge up to 0.1 are still read, because floor knees are
  often partly hidden or near the edge.
- Knee check now needs 3 bad frames in a row (`kneeFrames`) before it blocks,
  and runs all the time, not only at the top. One noisy frame does not spoil
  a rep.
- Normal mode now needs the knees in view. If the knees are out of view, the
  rep is blocked and the message asks the user to move back or tilt the camera.
  Knee mode still counts when the legs are out of view (upper-body mode).
- Elbow flare limit raised from 65 to 80 degrees (`maxElbowFlare`), and it now
  needs 4 bad frames in a row (`flareFrames`). A short noise spike is ignored.
- Hands-still tolerance raised from 0.12 to 0.18 and it now needs 6 bad frames
  in a row (`handMoveFrames`).
- Depth was made a little easier: top angle 150 (was 155), bottom angle 100
  (was 95).
- The side panel "Knees" row now shows the measured knee percent. The "How it
  counts" text says Normal push-ups need the knees in view.

## Next

- User tests the app on a phone browser and installs it to the home screen.
- Other AI posts the built app to GitHub Pages (see README for the base href).
- User tests both modes with a real camera and reports wrong messages or counts.
- Watch the "Knees" row and its percent. If it says "not in view" while the
  knees are on the floor, the camera needs to move back or tilt down.
- If good reps are still rejected as flared, raise `maxElbowFlare` above 80.
- If wide reps still count, lower it below 80.
- If good reps are rejected for moving hands, raise `handMoveTolerance` above
  0.18 or raise `handMoveFrames`.
- If floor knees in Normal mode still count, lower `kneeOnFloorRatio` or raise
  `minKneeVisibility`.
- If Normal mode still rejects lifted knees, check that the mobile pose code
  passes 3D world landmarks to `PushupRepCounter.update`.
- Fix issues the user reports, one by one.

## Open issues

- Normal mode no longer falls back to upper-body mode. If the whole body is not
  in view at the top, Normal mode asks the user to move back so the knees are
  visible. Upper-body mode is still on in Knee push-ups when the legs are out
  of view. If the knees hide only after the descent starts, the rep counts.
- The elbow flare check needs the 3D body points from the model. There is no
  image fallback for it.
- Live camera behavior not verified by an agent; no camera is available here.

## How to hand off

1. Run flutter analyze and flutter test.
2. Update this file: current state, done, next, open issues.
3. Commit with a clear message.
4. Tell the other agent the commit is ready.
