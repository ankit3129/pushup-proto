# Owner's Goal

## Long-term goal

A mobile app for competitive push-ups.

- Players are matched with other players of a similar rank.
- A match lasts 1 minute.
- The player who does more push-ups wins the match.
- The winner gains Elo points. The loser loses Elo points.
- The app tracks rank and shows it to the player.
- Think of it like a competitive game such as Valorant, but with push-ups.

The current web app is the prototype for the camera and the rep counter.
The final product is a mobile app.

## What the app does now

- Count push-up reps from a live camera feed.
- Check that the form is good while counting.
- Run in a web browser only.
- Work with a normal camera, in a normal room, with no extra gear.

## Two modes

- Normal push-ups: the whole body is in view. The knees must not touch the floor.
- Knee push-ups: the knees stay on the floor. The upper body must be in view.

## Form checks

- Count a rep only when the elbows bend and then straighten.
- Reject reps with flared elbows.
- Reject reps when the hands move too much.
- Reject bad form with a clear message, not a silent fail.

## Match rules (planned)

- Both players do push-ups for 1 minute.
- Only good reps count.
- The player with more good reps wins the match.
- The winner gains Elo points. The loser loses Elo points.
- Matchmaking pairs players who are close in Elo.
- Each player can see their rank and Elo.

## Who uses it

- The owner is new to coding and tests with a real camera.
- The app must give clear, simple feedback during use.
- Players need a fair match and a clear result.

## What success looks like

- Reps count correctly in both modes.
- Bad form is caught and explained.
- No false warnings on good reps.
- Players get matched fairly by rank.
- 1-minute matches end with a clear winner and updated Elo.
- The app is stable and easy to use.

## Roadmap

1. Finish the camera and rep counter in the web prototype.
2. Make the mobile app.
3. Add accounts, matchmaking, 1-minute matches, Elo, and ranks.
