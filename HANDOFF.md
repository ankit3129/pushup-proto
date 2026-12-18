# HANDOFF.md

Shared note between coding agents. Read it before you start. Update it before you stop.

## Current state

- Branch: main.
- Last verified: flutter analyze (no issues), flutter test (32 passed), flutter build web --release (ok).
- App served at http://127.0.0.1:8080/ (static server).
- No real-camera test done yet for the two push-up modes.

## Done

- Pose detection + rep counting prototype.
- Upper-body mode when legs are out of view.
- Frozen camera feed fix.
- Hand-still check made forgiving.
- Elbow flare rejection.
- Two modes: Normal push-ups and Knee push-ups.

## Next

- User tests both modes with a real camera and reports wrong messages or counts.
- Fix issues the user reports, one by one.

## Open issues

- None known. Live camera behavior not verified.

## How to hand off

1. Run flutter analyze and flutter test.
2. Update this file: current state, done, next, open issues.
3. Commit with a clear message.
4. Tell the other agent the commit is ready.