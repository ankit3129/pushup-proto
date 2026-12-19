# HANDOFF.md

Shared note between coding agents. Read it before you start. Update it before you stop.

## Current state

- Branch: main.
- Long-term goal: a mobile competitive app with Elo matchmaking and
  1-minute push-up matches. See OWNER_GOAL.md.
- Last change: added the player card onboarding after sign-in, unique username
  claims, and the automatic GitHub release update prompt. Used the Anthropic
  frontend-design skill (saved in `.opencode/skills/frontend-design/`).
- Latest counter tuning: knee-on-floor threshold 0.07. The knee height now
  uses the 3D world points when present, because the image points can read a
  lifted knee as low from a side or floor camera. Normal mode checks the knees
  at the top and ignores the knees during the descent.
- Last verified: flutter analyze (no issues), flutter test (72 passed),
  flutter build web --release (ok).
- Version: 0.5.0+5. Not released yet. Latest GitHub release is still v0.4.0.
- Accounts and the update prompt run only on the phone (`!kIsWeb`). The web
  build runs the counter directly.
- Firestore rules are in `firestore.rules` and `firebase.json`. They still must
  be deployed to project `push-up-fd8ae` before profile saves work. See README.
- No real-camera or real-phone test done yet for v0.4.0 or v0.5.0.

## Done in the last change

Added the player profile questions and the update prompt, with a new visual
identity for those screens.

- Saved Anthropic's frontend-design skill to
  `.opencode/skills/frontend-design/SKILL.md` and `LICENSE.txt`.
- Design direction from the skill: "weigh-in card" look. Palette: chalk
  `#E9EFE6`, ink `#10201A`, varsity cobalt `#1F44D6`, gold `#F2B233` for Elo,
  alert `#C8372D`. Type: Barlow Condensed for headlines, usernames, and big
  numbers; Barlow for body and forms. Fonts are bundled under SIL OFL
  (`assets/fonts/OFL.txt`).
- Sign-in page restyled to the chalk/cobalt look. Counter stays dark so the
  camera feed reads clearly, with Barlow fonts and a cobalt Account player card.
- New `lib/profile.dart`: pure Dart `PlayerProfile`, `ProfileDraft`,
  `ProfileGender`, validation rules, and username normalization. Ranges: age
  10 to 100, weight 25 to 300 kg, height 100 to 250 cm, max push-ups 0 to 500.
  Username: 3 to 20 letters, numbers, or underscores. Unique regardless of
  letter case.
- New `lib/profile_setup_page.dart`: two-step form after first sign-in.
  - Step 1 claims the username.
  - Step 2 asks age, gender, weight, height, and max push-ups.
  - A live cobalt player card at the top fills in as the player types. It has
    a hard ink shadow, the username in condensed display type, and an Elo
    badge.
  - Old accounts without these fields also see the form. Edit profile in the
    Account card opens the same form prefilled.
- `lib/account.dart`: loads or creates `users/{uid}`, saves the profile and
  reserves `usernames/{lowercaseName}` in one Firestore transaction, preserves
  existing Elo/wins/losses, and frees the old username on a rename.
  `ProfileController`/`ProfileScope` share the profile with the counter screen.
- `firestore.rules` + `firebase.json`: own-user rule for `users/{uid}`;
  `usernames/{name}` can be read (get) by signed-in players, created/updated/
  deleted only by the owner. Needs deployment to Firebase.
- New `lib/update_check.dart`: pure Dart version parsing/compare and GitHub
  release JSON parsing. Picks `pushup-counter-prototype.apk` (or another
  `.apk`), falls back to the release page, cleans release notes, formats size.
- New `lib/update_service.dart`: `UpdatePromptHost` checks
  `https://api.github.com/repos/ankit3129/pushup-proto/releases/latest` on
  app start and on resume. If the latest tag is newer than the installed
  version (`package_info_plus`), it shows `UpdateDialog` with release notes,
  APK size, **Download update** (opens the APK link with `url_launcher`), and
  **Not now**. Network/rate-limit errors stay silent. It asks once per release
  per app session. Account card has **Check for updates** for manual testing.
- New packages: `http`, `package_info_plus`, `url_launcher`. AndroidManifest
  has a VIEW https query for opening the download link.
- New tests: `test/profile_test.dart`, `test/update_check_test.dart` (25 new
  tests, 72 total).
- Version bumped to 0.5.0+5. To release: bump pubspec version, commit, push tag
  `v0.5.0`; the workflow builds the APK and publishes the release, and older
  installs will prompt to update.

## Done before that: Firebase accounts

Added Firebase accounts to the phone app.

- Firebase project `push-up-fd8ae`, Android app `com.example.pushup_proto`.
  `android/app/google-services.json` is in the repo and the
  google-services Gradle plugin 4.6.0 is added.
- New packages: `firebase_core`, `firebase_auth`, `cloud_firestore`.
- New `lib/account.dart`: `AuthGate` shows a sign-in page (email + password)
  on the phone, then the counter. The first sign-in creates
  `users/{uid}` with `email`, `elo: 1000`, `wins: 0`, `losses: 0`.
  A Sign out button is in the Account card. The web build skips accounts.
- Firestore security rule still has to be set in the console:
  `match /users/{uid} { allow read, write: if request.auth != null && request.auth.uid == uid; }`
- Version bumped to 0.4.0+4. Not released yet, not tested on a phone.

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

Made the Android APK actually count push-ups on the phone camera.

- New `lib/live_pose_native.dart`: phone camera with the `camera` plugin
  (back camera default, camera picker, camera permission asked on start) and
  MediaPipe Pose Landmarker in live stream mode. It turns each frame upright
  (`uprightRotationDegrees` rules from Google's MediaPipe gallery), converts
  YUV420 to RGBA, and passes image points turned upright plus 3D world
  landmarks to `PushupRepCounter`.
- New `lib/camera_preview_native.dart`: `CameraPreview` plus skeleton overlay.
- Skeleton drawing moved to `lib/skeleton_painter.dart`, shared by web and phone.
- `live_pose.dart` and `camera_preview.dart` now pick the native files on
  `dart:io` (Android) and the web files on `dart.library.js_interop`.
- Added `camera: ^0.12.2` to pubspec.
- AndroidManifest: CAMERA permission, camera feature, label "Push-up Counter".
- Version bumped to 0.3.0+3. README, AGENTS and the workflow release notes say
  the APK now has the live camera counter.
- Not tested on a real phone by an agent. The CI APK build is the first full
  compile of the Android Dart code.

## Done two changes ago

Fixed a real-camera report: Normal mode let a knee push-up count, and one rep
was missed.

- Root cause for the knee push-up: the knee-on-floor check used only the knee
  height above the hand. On the floor the knee joint sits higher than the wrist
  joint, so a real knee push-up reads a little above the 0.07 line and passed.
- The knee reading now also gives the 3D shoulder-hip-knee angle. A straight
  plank sits near 180 degrees; in a knee push-up the knee drops below the body
  line, so the angle bends well below. Normal mode counts the knees as on the
  floor when the height is low OR the angle is bent below `kneeStraightAngle`
  (160 degrees).
- worldPose() test helper rewritten as a real side-view body in meters (wrist
  on the floor, shoulder above it, torso along -x, knee height from ratio). The
  knee height and the hip angle now agree.
- New test: normal mode rejects knee push-ups when the knee height reads high.
- The missed rep was not reproduced in the tests. Ask the user for the message
  shown and the side-panel numbers (elbow angle, elbow flare, knees) when it
  happens.

## Done three changes ago

Fixed a real-camera report: on the way down the app said the arms or knees
were not in view. It should wait for the person to come back up.

- During a rep (phase up or down), a loss of view no longer shows a warning.
  The counter keeps the last message, keeps the phase, and waits for the pose
  to return. The HUD shows "Hold on · finish your rep" instead of "Body not in
  view".
- The knee check now runs only before the plank starts (phase waiting).
  Mid-rep, a hidden knee or a knee that reads low is ignored. It does not warn
  and does not mark the rep bad. Knee messages are removed from the rep reason
  text.
- Arm points can sit up to 0.2 outside the frame edge (was 0.1), so a hand at
  the bottom edge does not drop the frame.
- `dropoutCancelMs` raised from 1.5 s to 4.0 s. A loss shorter than that keeps
  the rep in progress. The cancel message is now "Rep cancelled. Get back into
  a plank."
- New tests: arms out of view at the bottom show no warning and the rep counts;
  knees reading low mid-rep show no warning and the rep counts.

## Done four changes ago

Fixed a real-camera report: on the way down the app said "Keep your hands
still" and "Show your shoulders", and no reps counted in either mode.

- The elbow angle now comes from the 3D world points when present. The 2D image
  angle changes with the camera view; research shows it can move over 40
  degrees while the joint holds still. The image angle is only a fallback.
- In upper-body mode the shoulder-to-hand reach now also uses the 3D points,
  so a front camera reads the chest drop better.
- The hand-still check is removed. It blocked good reps when the wrist point
  moved or wobbled at the bottom. The message and config fields are gone.
- Confidence floor lowered from 0.5 to 0.3 (`minVisibility`). A shoulder,
  elbow or wrist can now be up to 0.1 outside the frame edge and still count.
  If the image elbow point is missing but 3D points exist, the arm still counts.
- If the frame loses the arm for less than 350 ms, the screen keeps the last
  message and does not flash a warning.
- Rep-in-progress cancel time raised from 0.7 s to 1.5 s so a short pose loss
  at the bottom does not cancel the rep.
- New tests: 3D elbow bend counts when the image arm looks straight; moderate
  confidence arms still count; wrist movement no longer blocks a rep in either
  mode. Removed the old moving-hands rejection tests.
- UI text updated: the setup tip says elbows about 90 degrees, and the "How it
  counts" text no longer says hands must stay still.
- 3D world pose test helper now builds a real elbow bend and sets knee height
  relative to the hand, so 3D tests stay honest.

## Done five changes ago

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

## Done six changes ago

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

## Done seven changes ago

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

## Done eight changes ago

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

- Deploy `firestore.rules` to Firebase project `push-up-fd8ae` (console or
  `firebase deploy --only firestore:rules --project push-up-fd8ae`). Profile
  saves need the rules for `users` and `usernames`.
- Commit is on `main`. To ship the phone update, push tag `v0.5.0` so the
  Android APK workflow builds and publishes the release. Test the APK on a real
  phone: sign in, finish the player card, edit the card, sign out and back in.
- Test the update prompt: install v0.5.0, then push a newer version (for
  example bump to 0.5.1+6 and tag `v0.5.1`). The old install should show the
  update dialog on start or resume. Account card has **Check for updates**.
- If profile saves fail with a permission message, the Firestore rules are not
  deployed yet. If username claims fail, check that the `usernames` get rule
  allows signed-in reads.
- Fix issues the user reports, one by one.

## Open issues

- The update prompt opens the APK download link in the browser. The player must
  open the downloaded file to install it; Android may ask to allow installs
  from the browser. The app does not download or install the APK itself.
- The GitHub API is called without a token (60 requests per hour per IP). One
  check on start and resume is well under the limit. A 403 or offline error is
  ignored silently.
- Usernames are reserved in `usernames/{lowercaseName}`. If a player deletes
  their account, the claim is not released yet because account deletion is not
  built.
- Firestore rules are in the repo but not yet deployed by an agent (no Firebase
  login here).
- Real-phone tests are still needed for sign-in, profile setup, update prompt,
  and both push-up modes.
- Normal mode no longer falls back to upper-body mode. If the whole body is not
  in view at the top, Normal mode asks the user to move back so the knees are
  visible. Upper-body mode is still on in Knee push-ups when the legs are out
  of view. If the knees hide only after the descent starts, the rep counts.
- The hand-still check is removed. A squat in front of the camera could count
  if the arms bend like a push-up and the knees pass the knee check.
- The elbow flare check needs the 3D body points from the model. There is no
  image fallback for it.
- Live camera behavior not verified by an agent; no camera is available here.

## How to hand off

1. Run flutter analyze and flutter test.
2. Update this file: current state, done, next, open issues.
3. Commit with a clear message.
4. Tell the other agent the commit is ready.
