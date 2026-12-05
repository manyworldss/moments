// Downloads one still for each film moment from TMDB.
//
//   npm run stills            fetch every film that doesn't have a still yet
//   npm run stills -- <id>    fetch (or refetch) one
//
// Needs TMDB_TOKEN (the API Read Access Token) in web/.env.local. The token
// is only read here, at build time. The app never calls TMDB.
//
// Output: src/stills/<moment-id>.webp, plus src/stills/index.json with the
// TMDB id and image path for each one, so a still can be traced and credited.
// To pick a different image, set its file_path in PICKS below and refetch.
//
// This product uses the TMDB API but is not endorsed or certified by TMDB.

import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const here = dirname(fileURLToPath(import.meta.url))
const root = join(here, '..', '..')
const outDir = join(here, '..', 'src', 'stills')
const indexPath = join(outDir, 'index.json')

// Hand-picked TMDB image paths. The top-voted backdrop is often promotional
// art rather than a frame from the film, so pick a real still, ideally one
// that shows the place. Leave a film out to take the top-voted one.
const PICKS = {
  'boyz-n-the-hood-los-angeles-1991': '/6N2aaG46UYcgef7Vg8aUKp59poe.jpg',
  'la-haine-chanteloup-les-vignes-1995': '/hsqfWqFEvkZfFurIxIAAWJbxjg2.jpg',
  'city-of-god-rio-de-janeiro-1981': '/5p3aTxtUtZHCHwYsuycutmxIhND.jpg',
  'moonlight-miami-2016': '/A9KPbYTQvWsp51Lgz85ukVkFrKf.jpg',
  'parasite-seoul-2019': '/TU9NIjwzjoKPwQHoHshkFcQUCG.jpg',
  'chungking-express-hong-kong-1994': '/hqyA3dCWdc0cCH2Ba8ZhZTjDA8y.jpg',
  'before-sunrise-vienna-1994': '/tD3an4ybgcEKwRgEmfT2vSwlW2m.jpg',
  'the-third-man-vienna-1949': '/wsosSaUQjIXigkHmkyJ3Be5SoBr.jpg',
  'roman-holiday-rome-1953': '/oqhc1FflJVZJRG38haywo8TCjOP.jpg',
  'amelie-montmartre-1997': '/9Y9K6LeLrMeofOvX7hZW36Aj3OG.jpg',
  'taxi-driver-manhattan-1976': '/orjyEE9ZcMefTsN8zT5ryQTdkIz.jpg',
  'rocky-philadelphia-1975': '/wC36tEU7AqP5llAvjXkZhZ248tX.jpg',
  'the-battle-of-algiers-casbah-1957': '/ze7GsNSv418o7pzqc9fb00LWWDk.jpg',
  'trainspotting-edinburgh-1996': '/6zVGYGvGeusEnXXPaIAru06adXf.jpg',
  'atlantics-dakar-2019': '/maoyVDfkyavYQXX0OcMlPQL14sv.jpg',
  'slumdog-millionaire-mumbai-2008': '/aw4fluf1jofjw5luQOjCX9lJzJ.jpg',
  'y-tu-mama-tambien-huatulco-1999': '/orIxqUMEcU3DT7qCs16Si8KWjBO.jpg',
  'lost-in-translation-tokyo-2003': '/45He7gApNQyDbqCDjxew9BnHzjf.jpg', // Bob and Charlotte at the New York Bar
  'superbad-glendale-2007': '/wbhpzzvQylsXsjpDhqysdKA6WS5.jpg', // McLovin's Hawaii ID
  'memories-of-murder-hwaseong-1986': '/szNHLSXvR25jco4l8splUzv9WUY.jpg', // the golden field and the dirt road
  'the-thing-antarctica-1982': '/cgDqdDWx9qSNTedD9MNCuH0a0cB.jpg', // the dog in the station
  'kill-bill-vol-1-tokyo-2003': '/pCzubBRvlhj0aXfDNyKVNG6t54o.jpg', // the motorbike through Tokyo
  'beasts-of-no-nation-west-africa-2015': '/xy0rkAsX9gx0ebsKKjGIPPWAsyR.jpg', // the convoy on a red dirt road
  'the-harder-they-fall-redwood-2021': '/cl9R9x0ppBTDxfJ3dIWqLIYfRxH.jpg', // Redwood's main street
  'sinners-clarksdale-2025': '/dA56KiZfqf6gSpmnRM97nuOpgNo.jpg', // a car through the cotton fields
  'the-holdovers-boston-1970': '/fdfJVwWnMVTb3pWcODEKIlROWLP.jpg', // the Brattle Book Shop, Boston
  'dune-wadi-rum-2021': '/h3HsfV8Kn9Sz2QWUYYdP5ya23hx.jpg', // Paul and Jessica in the rock desert
  'dune-part-two-liwa-2024': '/imuQ2yxiwgmBLCfqjLuqoqI2Tq8.jpg', // Harkonnen soldiers floating up the rock under an orange sky
}

const WIDTH = 1280
const QUALITY = 74

async function token() {
  if (process.env.TMDB_TOKEN) return process.env.TMDB_TOKEN
  const env = await readFile(join(here, '..', '.env.local'), 'utf8').catch(() => '')
  const line = env.split('\n').find((l) => l.startsWith('TMDB_TOKEN='))
  if (!line) throw new Error('TMDB_TOKEN is missing. Put it in web/.env.local.')
  return line.slice('TMDB_TOKEN='.length).trim()
}

async function tmdb(path, auth) {
  const res = await fetch(`https://api.themoviedb.org/3${path}`, {
    headers: { Authorization: `Bearer ${auth}`, Accept: 'application/json' },
  })
  if (!res.ok) throw new Error(`TMDB ${res.status} for ${path}`)
  return res.json()
}

async function findMovie(film, year, auth) {
  const q = new URLSearchParams({ query: film.title, year: String(year), include_adult: 'false' })
  const { results } = await tmdb(`/search/movie?${q}`, auth)
  const exact = results.find((r) => r.title.toLowerCase() === film.title.toLowerCase())
  return exact ?? results[0]
}

// Backdrops without text on them read best as a frame.
function bestBackdrop(images) {
  const textless = images.backdrops.filter((b) => b.iso_639_1 === null)
  const pool = textless.length ? textless : images.backdrops
  return [...pool].sort((a, b) => b.vote_average - a.vote_average || b.width - a.width)[0]
}

async function main() {
  const auth = await token()
  const only = process.argv[2]
  const films = JSON.parse(await readFile(join(root, 'data', 'moments.json'), 'utf8'))
  const index = existsSync(indexPath) ? JSON.parse(await readFile(indexPath, 'utf8')) : {}
  await mkdir(outDir, { recursive: true })

  for (const m of films) {
    if (only && m.id !== only) continue
    const out = join(outDir, `${m.id}.webp`)
    if (!only && existsSync(out)) continue
    process.stdout.write(`${m.id}: `)

    const movie = await findMovie(m.film, m.year_released, auth)
    if (!movie) {
      console.log('not found on TMDB, skipped')
      continue
    }
    const images = await tmdb(`/movie/${movie.id}/images?include_image_language=null,en`, auth)
    const file = PICKS[m.id] ?? bestBackdrop(images)?.file_path
    if (!file) {
      console.log(`no backdrops for TMDB ${movie.id}, skipped`)
      continue
    }

    const res = await fetch(`https://image.tmdb.org/t/p/w${WIDTH}${file}`)
    if (!res.ok) throw new Error(`image ${res.status} for ${file}`)
    const img = sharp(Buffer.from(await res.arrayBuffer())).resize({ width: WIDTH, withoutEnlargement: true })
    const info = await img.webp({ quality: QUALITY }).toFile(out)

    index[m.id] = { tmdb_id: movie.id, tmdb_title: movie.title, file_path: file, width: info.width, height: info.height }
    console.log(`${movie.title} (${movie.release_date?.slice(0, 4)}), ${Math.round(info.size / 1024)} KB`)
  }

  const sorted = Object.fromEntries(Object.entries(index).sort(([a], [b]) => a.localeCompare(b)))
  await writeFile(indexPath, JSON.stringify(sorted, null, 2) + '\n')
}

main().catch((e) => {
  console.error(e.message)
  process.exit(1)
})
