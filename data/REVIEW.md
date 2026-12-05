# Data review

Imported from Notion (MOMENTS (MOVIES) and its MOMENTS subpage) on 2026-11-23.
Delete items as they're resolved.

## Needs a decision

- [ ] **Sports moments are drafts** (`data/sports.json`, `"draft": true`). Written to try the design, so check the facts and edit as needed. The app labels them Draft. Things I'm least sure of:
  - Kinshasa, Medellín and Abidjan pins are city centres, not exact spots.
  - Drogba: the match against Sudan was in Omdurman, as far as I know. The moment is pinned to Abidjan because the appeal was aimed at the country; Omdurman is listed as a second location.
  - Eto'o at Zaragoza: the 0–2 score.
  - Istanbul: Gerrard's goal is described as "early in the second half" rather than the exact minute.
  - Dani Alves: the line about an ad agency helping plan the campaign is based on press reports at the time. His 2024 conviction and 2025 appeal are included; decide whether that belongs in the moment.

- [ ] **The Harder They Fall**: `location_thesis` is empty and `year_set` is `null` (the film never gives a year). The primary city is set to Redwood, one of the film's two invented towns (the other is Maysville). Coordinates point at Santa Fe, where it was shot. Confirm or change.
- [ ] **Sinners**: `cultural_moment` calls it Coogler's follow-up to Creed III. He produced Creed III but didn't direct it; the last film he directed before Sinners was Black Panther: Wakanda Forever (2022).
- [ ] **Sinners**: `historical_context` says "colored groups". Worth rewording before this is public.
- [ ] **Sinners**: the seed still ends with "this is a Western film that takes Asian and Black culture seriously", adapted from the Kill Bill seed.
- [ ] **Beasts of No Nation**: `year_set` is 2015, the release year, because the film never dates itself.
- [ ] **Connections that look copied**: Sinners and Drive My Car both list `oldboy-2003` as a contemporary (from Kill Bill). Beasts lists `12-years-a-slave-2013` under `influenced`, but that film came out two years earlier.
- [ ] **Connections to things that aren't films**: Drive My Car's `chekhov-plays` and Beasts' `beasts-of-no-nation-novel-2005`. Decide whether connections can point at books and plays.
- [ ] **In the Mood for Love**: country is "China". In 1962 Hong Kong was a British colony, as the entry's own `historical_context` says.

## Changed from the Notion copy

Fixes from the build doc's list:

- A Clockwork Orange: London coordinates (they were Tokyo's). Rewrote the seed's cultural line, which was copied from Kill Bill.
- The Harder They Fall: rewrote the seed (it described Sinners). The location and id were also copied from Sinners (Natchez, Mississippi, 1932) and are replaced.
- Sinners: `year_set` 1932, `year_released` 2025.
- Beasts of No Nation: city `(Unnamed)`, country `West Africa`, thesis and `historical_context` no longer tie it to one country, seed no longer says "Ghana 2003". Coordinates kept as Ghana but the longitude sign was flipped (the old point was in Togo).
- Drive My Car: `hidden_gem` to `cultural_classic`. Seed trimmed from prose back to instructions.
- Kill Bill: four copies down to one. Friday: two copies down to one.
- Ids normalized to `title-place-year`. `year` split into `year_set` and `year_released` on every moment.
- Poster and still links cleared.

Other fixes:

- Sinners: runtime 123 to 137, aspect ratio 2.35:1 to 2.76:1 (Ultra Panavision 70; IMAX sections are 1.43:1). Clarksdale coordinates moved about 24 km to the city center.
- Beasts of No Nation: language "English/French/Bammer" to "English / Twi".
- A Clockwork Orange: "Alexander" to "Alex" in the thesis. Alexander is the writer whose home they break into.
- Connections: empty strings removed, free text turned into ids (for example "Menace to society-1993" to `menace-ii-society-1993`).
- Spelling and punctuation only, no rewording: heinous, prevalent, tumultuous, "Chris Tucker's delivery", "Ice Cube's delivery", "one of the first", Americans, "so is drug and gang violence", "heat up", Asian, "Jim Crow era", "all the cards", "Coogler shows", Miles Caton, From Dusk Till Dawn.
- Drive My Car: removed a stray "Avoid Wikipedia tone." from `curator_notes`.

## Added 30 Nov 2026: The Holdovers, Dune, Dune: Part Two

All three have a drafted read (`read_draft: true`). Checked by web search: The Holdovers was shot at 1.66:1; Barton Academy was built from five Massachusetts campuses; the Brattle Book Shop in Boston is a location; Part Two spent about a month in the Liwa desert, Abu Dhabi, and returned to Wadi Rum, Jordan.

Still worth a look:

- Dune and Part Two are pinned at filming locations (Wadi Rum, Liwa), the same way Beasts of No Nation is. Arrakis has no coordinates. `year_set` is the release year.
- The Holdovers is pinned at the Brattle Book Shop for the Boston trip. The read says Angus visits his father on that trip; check the wording.
- Dune: "six Oscars" and "in cinemas and on HBO Max in the US on the same day". Part Two: Oscars for Best Sound and Best Visual Effects; Giedi Prime shot with an infrared camera.
- Part Two's still is the Harkonnen soldiers floating up the rock under an orange sky. The read calls it "early in the film".

## Added 30 Nov 2026: first music moment, DMX at Woodstock ’99

Draft (`draft: true`, `read_draft: true`). Checked by web search: Woodstock ’99 ran 22–25 July 1999 at the former Griffiss Air Force Base in Rome, New York; more than 200,000 attended.

Still worth a look:

- DMX's date, Friday 23 July, comes from a fan-run concert archive.
- "Often named as one of the best sets of the festival" is a judgement; keep or cut.
- No free photo of the set exists on Wikimedia Commons, so it uses the board. Photos of DMX from other shows exist but would be misleading here.

## Themed weeks (`data/weeks.json`)

Parked on 1 Dec 2026 until there are more users; the list is empty, so the daily rotation runs as normal. The code is still there: add a week (id, title, start, days, intro, moment ids) and it takes over the daily pick for its days.

## Added 1 Dec 2026: Memories of Murder and The Thing

Both drafts (`read_draft: true`). Checked by web search: Memories of Murder is 1.85:1 and 131 min (Criterion); the Hwaseong killings ran 1986–1991; Lee Choon-jae was identified by DNA in 2019 and confessed to 14 killings; the statute of limitations had run out in 2006; the tunnel scenes were shot at Jukbong tunnel in Jinju. The Thing is 109 min (BFI) and 2.39:1 (IMDb; some say 2.35:1); the outpost was a set on the Salmon Glacier north of Stewart, BC; interiors on refrigerated sets in LA.

Still worth a look:

- Memories of Murder is pinned in the Taean area of Hwaseong, the area of the real case, not a film location.
- “Bong has said that look was meant for the killer” is widely reported; worth a quote to back it.
- The Thing: “you can see the actors’ breath” on the cold sets, and “twelve men”.

## Save one

Film list from `npm run saveone`: the 30 most-voted films on TMDB for each year from 1960. Posters load from TMDB’s image server (allowed in the Caddyfile’s CSP).

## 4 Dec 2026: all 42 approved on the Content Board

All reads checked and approved by the editor (no wording changes). `draft` and
`read_draft` removed. The Harder They Fall: `year_set` set to 2021, the release
year (same rule as Beasts of No Nation and Dune), and a thesis added, so it now
makes the rotation. Superbad (added 4 Dec) is still a draft.
