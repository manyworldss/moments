// Builds src/links.json: outside links and songs for each moment.
//
//   npm run links
//
// Films: the TMDB id (for a Letterboxd link) and the IMDb id, from TMDB.
// Needs TMDB_TOKEN in web/.env.local, like npm run stills.
//
// Songs: details for the tracks listed in SONGS below, from Apple's public
// iTunes lookup (no key needed). The app streams Apple's 30-second preview
// only when someone presses play, and links to the full song in Apple Music.

import { readFile, writeFile } from 'node:fs/promises'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const root = join(here, '..', '..')
const out = join(here, '..', 'src', 'links.json')

// Moment id → Apple Music track id. Find one with
// https://itunes.apple.com/search?entity=song&term=<song and artist>
const SONGS = {
  'kool-herc-bronx-1973': 1304436177, // Apache, Incredible Bongo Band (a Herc break, not the party)
  'beatles-rooftop-london-1969': 1606897217, // Get Back (The Rooftop Performance, Take 3)
  'do-the-right-thing-brooklyn-1989': 1444178771, // Fight the Power, from the soundtrack
  'lost-in-translation-tokyo-2003': 164362694, // Just Like Honey, from the soundtrack
  'in-the-mood-for-love-hong-kong-2000': 641605071, // Yumeji's Theme, Shigeru Umebayashi
  'dmx-woodstock-rome-1999': 1434901439, // Ruff Ryders' Anthem, DMX
  'lauryn-hill-kingston-1998': 1276760748, // Doo Wop (That Thing)
  'outkast-source-awards-new-york-1995': 266365447, // Player's Ball
  'wu-tang-staten-island-1993': 1746566980, // C.R.E.A.M.
  'mobb-deep-queensbridge-1995': 255345554, // Shook Ones, Pt. II
  'fleetwood-mac-sausalito-1976': 594061856, // Dreams
  'sade-live-aid-wembley-1985': 1756137099, // Your Love Is King, live at Live Aid
  'mac-miller-pittsburgh-2011': 1846449965, // Frick Park Market
  'daft-punk-coachella-indio-2006': 697196125, // Veridis Quo
  'dangelo-voodoo-new-york-2000': 1440841917, // Untitled (How Does It Feel)
  'kate-bush-east-wickham-1985': 1675375090, // Running Up That Hill
  'the-weeknd-house-of-balloons-toronto-2011': 1558942156, // House of Balloons / Glass Table Girls (Original)
  'leon-thomas-grammys-los-angeles-2024': 1770205275, // MUTT
  'raye-brits-london-2024': 1668176885, // Escapism.
  'steve-lacy-compton-2017': 1207820258, // Dark Red
  'madvillainy-los-angeles-2004': 887699511, // Accordion
  'khruangbin-burton-2015': 1098176721, // People Everywhere (Still Alive)
  'tame-impala-currents-fremantle-2015': 1440838060, // Let It Happen
}

// Apple dates some albums by a later remaster; the original year wins.
const YEAR = { 'wu-tang-staten-island-1993': '1993' }

// Songs Apple doesn't have previews for: moment id → Deezer track id. Find one
// with https://api.deezer.com/search?q=artist:"<artist>" track:"<song>"
const DEEZER = {
  'frank-ocean-fallon-new-york-2012': 97328578, // Pyramids, Frank Ocean
}

async function token() {
  if (process.env.TMDB_TOKEN) return process.env.TMDB_TOKEN
  const env = await readFile(join(here, '..', '.env.local'), 'utf8').catch(() => '')
  const line = env.split('\n').find((l) => l.startsWith('TMDB_TOKEN='))
  if (!line) throw new Error('TMDB_TOKEN is missing. Put it in web/.env.local.')
  return line.slice('TMDB_TOKEN='.length).trim()
}

async function getJson(url, headers = {}) {
  const res = await fetch(url, { headers: { Accept: 'application/json', ...headers } })
  if (!res.ok) throw new Error(`${res.status} for ${url}`)
  return res.json()
}

// Our copy uses curly apostrophes.
const curly = (s) => s.replace(/'/g, '’')

async function main() {
  const auth = { Authorization: `Bearer ${await token()}` }
  const films = JSON.parse(await readFile(join(root, 'data', 'moments.json'), 'utf8'))
  const links = {}

  for (const m of films) {
    const q = new URLSearchParams({ query: m.film.title, year: String(m.year_released) })
    const { results } = await getJson(`https://api.themoviedb.org/3/search/movie?${q}`, auth)
    const movie = results.find((r) => r.title.toLowerCase() === m.film.title.toLowerCase()) ?? results[0]
    if (!movie) {
      console.log(`${m.id}: not found on TMDB`)
      continue
    }
    const ids = await getJson(`https://api.themoviedb.org/3/movie/${movie.id}/external_ids`, auth)
    links[m.id] = { tmdb: movie.id, imdb: ids.imdb_id ?? null }
    console.log(`${m.id}: tmdb ${movie.id}, imdb ${ids.imdb_id}`)
  }

  for (const [id, track] of Object.entries(SONGS)) {
    const { results } = await getJson(`https://itunes.apple.com/lookup?id=${track}&entity=song`)
    const t = results.find((r) => r.trackId === track)
    if (!t) {
      console.log(`${id}: Apple track ${track} not found`)
      continue
    }
    links[id] = {
      ...links[id],
      song: {
        title: curly(t.trackName.replace(/\s*\((?:Theme )?From .*\)$/i, '').replace(/\s*[([](?:feat\.|with ).*?[)\]]/i, '').replace(/\s*\(Live at .*\)$/i, ' (live)')),
        artist: curly(t.artistName),
        apple_id: t.trackId,
        preview: t.previewUrl,
        url: t.trackViewUrl.split('?')[0] + `?i=${t.trackId}`,
        // The album the song is from, with Apple's cover art at 600px.
        album: curly(t.collectionName.replace(/\s*-\s*(Single|EP)$/i, '').replace(/\s*\(Original.*\)$/i, '')),
        art: t.artworkUrl100?.replace('100x100bb', '600x600bb'),
        year: YEAR[id] ?? t.releaseDate?.slice(0, 4),
      },
    }
    console.log(`${id}: ${t.trackName}, ${t.artistName}`)
  }

  for (const [id, track] of Object.entries(DEEZER)) {
    const t = await getJson(`https://api.deezer.com/track/${track}`)
    if (!t.id) {
      console.log(`${id}: Deezer track ${track} not found`)
      continue
    }
    links[id] = { ...links[id], song: { title: curly(t.title), artist: curly(t.artist.name), deezer: t.id, url: t.link, album: curly(t.album.title), art: t.album.cover_xl, year: t.release_date?.slice(0, 4) } }
    console.log(`${id}: ${t.title}, ${t.artist.name} (Deezer)`)
  }

  await writeFile(out, JSON.stringify(links, null, 2) + '\n')
}

main().catch((e) => {
  console.error(e.message)
  process.exit(1)
})
