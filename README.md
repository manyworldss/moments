# Moments

A daily app about moments in film, sport and music. Each moment is one thing that happened in one place, in one year.

Everyone sees the same moment on the same day. There’s also Save one, which shows films or albums from a year and asks you to keep one. The web app also has a daily guessing game; the iOS app dropped it.

The web app is live at https://takeatrip.up.railway.app. It’s the testbed: what works there goes into the iOS app.

## What’s here

- `data/`: the content, edited by hand.
  - `moments.json`: film moments.
  - `sports.json`: sport moments.
  - `music.json`: music moments.
  - `rotation.json`: the order moments appear in, one a day.
  - `weeks.json`: themed weeks. Empty for now; the code stays.
  - `REVIEW.md`: open questions about the data.
- `scripts/validate-moments.mjs`: checks `moments.json` against the schema.
- `web/`: the web app (React, Vite, TypeScript). See `web/README.md`.
- `ios/`: the SwiftUI app and its widget. Uses the same content as the web app.
- `docs/ios-plan.md`: decisions for the iOS app so far.
- `Dockerfile`, `Caddyfile`: how the web app is built and served on Railway.

## Content

There are 96 moments: 33 films, 28 sports and 35 music. 54 are still drafts. A draft has `"draft": true` and the app labels it Draft. Moments are tracked on the Notion Content Board (one row per moment, Draft or Approved) until they’re checked.

## Check the data

```
node scripts/validate-moments.mjs
```

Needs Node 18 or newer. Nothing to install. It only checks film moments for now.

## Data rules

- Ids are `title-place-year`: `drive-my-car-hiroshima-2021`. Films use the release year.
- `year_set` is when the moment takes place. For films, `year_released` is when it came out.
- `poster_url` stays `null` and `still_urls` stays empty. Film stills come from TMDB at build time (see below), and sport photos from Wikimedia Commons.
- `connections` hold ids, not titles, so they can be linked later.
- `llm_narrative_seed` is instructions and facts for the model, written for that moment only. It isn’t finished prose.
- `curator_notes` is internal and never shown in the app.

## Run the web app

```
cd web
npm install
npm run dev
```

`web/README.md` covers routes, maps, fonts and the build scripts.

## Media

- Film stills: `npm run stills` picks them from TMDB (needs `TMDB_TOKEN` in `web/.env.local`) and records them in `web/src/stills/index.json`. The image files aren’t committed; `npm run fetch-stills` downloads them again, no token needed.
- Sport photos: `npm run photos` downloads them from Wikimedia Commons. They’re public domain or Creative Commons, so they’re committed, and the app shows the credit under each one.
- City maps: `npm run maps` draws them from OpenStreetMap data into `web/src/maps/`. Some moments don’t have a map yet.

## Deploy

Merging to `main` deploys to Railway. The Docker build fetches the stills, runs `npm run export-app` (which packs the content and media the iOS app loads from `/app/`), then builds the site. If a still can’t be fetched, the build fails and the live site stays as it was.

`railway up` deploys the current folder by hand.

## iOS

Open `ios/Moments.xcodeproj` in Xcode. The app ships with a copy of the content and fetches a fresh one from the site, so new moments arrive without an App Store update. Run `npm run export-app` in `web/` before building so the built-in copy is current.

`ios/scripts/testflight.sh` archives the app and uploads it to TestFlight without opening Xcode. The build number is the repo’s commit count.
