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
  'in-the-mood-for-love-hong-kong-2000': 641605071, // Yumeji's Theme, Shigeru Umebayashi
  'dmx-woodstock-rome-1999': 1434901439, // Ruff Ryders' Anthem, DMX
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
        title: curly(t.trackName.replace(/\s*\((?:Theme )?From .*\)$/i, '')),
        artist: curly(t.artistName),
        apple_id: t.trackId,
        preview: t.previewUrl,
        url: t.trackViewUrl.split('?')[0] + `?i=${t.trackId}`,
      },
    }
    console.log(`${id}: ${t.trackName}, ${t.artistName}`)
  }

  await writeFile(out, JSON.stringify(links, null, 2) + '\n')
}

main().catch((e) => {
  console.error(e.message)
  process.exit(1)
})
