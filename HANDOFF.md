# HANDOFF.md

Shared note between coding agents. Read it before you start. Update it before you stop.

## Current state

- Branch: main.
- Last change: this round fixes the real-camera problems: knees often out of
  view or low confidence, hands check too strict, elbows check too strict.
- Latest tuning: knee-on-floor threshold lowered from 0.25 to 0.10 because
  normal push-ups were flagged as knees on the floor. Awaiting the user's
  reported Knees percent to tune further.
- Last verified: flutter analyze (no issues), flutter test (39 passed),
  flutter build web --release (ok).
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

## Done in the last change

The last round was too strict on a real camera. These changes loosen it:

- Knee reading now uses both the 3D points and the image points and takes the
  smaller lift value. A knee on the floor reads low from either source.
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

- User tests both modes with a real camera and reports wrong messages or counts.
- Watch the "Knees" row and its percent. If it says "not in view" while the
  knees are on the floor, the camera needs to move back or tilt down.
- If good reps are still rejected as flared, raise `maxElbowFlare` above 80.
- If wide reps still count, lower it below 80.
- If good reps are rejected for moving hands, raise `handMoveTolerance` above
  0.18 or raise `handMoveFrames`.
- If floor knees in Normal mode still count, lower `kneeOnFloorRatio` or raise
  `minKneeVisibility`.
- Fix issues the user reports, one by one.

## Open issues

- Normal mode no longer falls back to upper-body mode. If the whole body is not
  in view, Normal mode asks the user to move back so the knees are visible.
  Upper-body mode is still on in Knee push-ups when the legs are out of view.
- The elbow flare check needs the 3D body points from the model. There is no
  image fallback for it.
- Live camera behavior not verified by an agent; no camera is available here.

## How to hand off

1. Run flutter analyze and flutter test.
2. Update this file: current state, done, next, open issues.
3. Commit with a clear message.
4. Tell the other agent the commit is ready.
