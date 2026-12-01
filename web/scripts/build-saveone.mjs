// Builds src/saveone.json: the best-known films of each year, for Save one.
//
//   npm run saveone
//
// For each year, the 30 films with the most votes on TMDB (votes, not
// ratings: the films most people saw, which is what brings memories back).
// Stores the title, year, genres, poster path, and TMDB's audience rating
// (out of 10) and vote count, for the reveal after you pick. Posters load from TMDB's
// image server when shown. Needs TMDB_TOKEN in web/.env.local.

import { readFile, writeFile } from 'node:fs/promises'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const out = join(here, '..', 'src', 'saveone.json')
const FROM = 1970
const TO = new Date().getFullYear() - 1
const PER_YEAR = 30

async function token() {
  if (process.env.TMDB_TOKEN) return process.env.TMDB_TOKEN
  const env = await readFile(join(here, '..', '.env.local'), 'utf8').catch(() => '')
  const line = env.split('\n').find((l) => l.startsWith('TMDB_TOKEN='))
  if (!line) throw new Error('TMDB_TOKEN is missing. Put it in web/.env.local.')
  return line.slice('TMDB_TOKEN='.length).trim()
}

const curly = (s) => s.replace(/'/g, '’')

async function main() {
  const auth = { Authorization: `Bearer ${await token()}`, Accept: 'application/json' }
  const get = async (url) => {
    const res = await fetch(url, { headers: auth })
    if (!res.ok) throw new Error(`${res.status} for ${url}`)
    return res.json()
  }
  const films = []
  for (let y = FROM; y <= TO; y++) {
    const got = []
    for (let page = 1; got.length < PER_YEAR && page <= 3; page++) {
      const q = new URLSearchParams({
        primary_release_year: String(y),
        sort_by: 'vote_count.desc',
        include_adult: 'false',
        page: String(page),
      })
      const { results } = await get(`https://api.themoviedb.org/3/discover/movie?${q}`)
      for (const r of results) if (r.poster_path && got.length < PER_YEAR) got.push(r)
    }
    for (const r of got) films.push({ id: r.id, t: curly(r.title), y, g: r.genre_ids, p: r.poster_path, r: Math.round(r.vote_average * 10) / 10, v: r.vote_count })
    process.stdout.write(`${y} `)
  }
  await writeFile(out, JSON.stringify(films) + '\n')
  console.log(`\n${films.length} films`)
}

main().catch((e) => {
  console.error(e.message)
  process.exit(1)
})
