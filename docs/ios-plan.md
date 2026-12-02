# Moments for iOS: the plan so far

The web app stays (daily games like this live on the web too). It's the
testbed: we find out what works there with real users, then build the iOS
app around what earned its place. Collected from decisions made up to
1 December 2026.

## Order of work

1. Content and the beta on the web first. No new features until then.
2. Then the native iOS app, built from what the beta showed.

## Feel: fluid, native motion

Animations have to make sense and add to the flow, not decorate it.

- Shared-element transitions: the map card on Today grows into the moment
  page; a stamp flies into the passport when a moment is opened.
- Spring physics throughout (SwiftUI springs), interruptible gestures,
  swipe back from any screen.
- The flap board, the year roll and the map pull-back rebuilt natively, so
  they run at full frame rate.
- Respect Reduce Motion: every animation needs a calm fallback.

## Haptics (a must)

Paired with the motion, never on their own:

- Saving a moment, a stamp landing in the passport.
- A right or wrong guess.
- The flap board settling, the year roll stopping.
- Save one: picking the film you keep.

## Accounts and sync

- Accounts arrive with the iOS build: Sign in with Apple and Google.
- Saved, notes and the passport sync (iCloud or the account).
- Everything stays free for now.

## Lists (with accounts)

- Lists you can name and share ("My Queens rap moments").
- Saved becomes your first list. Maybe follow a friend's lists later.
- Not before accounts and sharing exist: without them they just duplicate
  Saved.

## Habit, without streaks

- A morning notification with the day's moment (the DailyArt model:
  one item a day, a short read, an archive).
- No streaks, no points.

## Carry over from the web

- Daily guess with clue layers, share squares.
- Save one with ratings reveal.
- Song previews with album covers; film stills; sport photos with credits.
- Passport, Saved, Where were you notes, On this day, Near / Around.
