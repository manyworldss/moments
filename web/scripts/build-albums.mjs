// Builds src/albums.json: the best-known albums of each year, for Save one.
//
//   npm run albums
//
// Famous means two things here, both needed:
//   1. Written about: studio albums with articles in the most Wikipedia
//      languages (from Wikidata). No live albums, compilations, soundtracks
//      or Christmas records.
//   2. Listened to: ranked by how much the album's most played song is played
//      on Deezer now (and the artist has at least MIN_FANS fans). This drops
//      albums Wikipedia editors love and most people never heard.
// The 30 most played per year are kept, one per artist. For each: the
// cover, the most played track (a Deezer id; the app gets a fresh 30-second
// preview through our /deezer/track proxy), and the critics' score: the
// average of the reviews in the album's English Wikipedia "Professional
// ratings" box, each put on a 0–10 scale (at least 3 reviews), plus
// Pitchfork's own score where it's listed.
// No keys needed. Takes a while (Wikidata is slow); progress is printed.

import { readFile, writeFile } from 'node:fs/promises'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const out = join(here, '..', 'src', 'albums.json')
const cacheFile = join(here, '..', '.albums-cache.json')
const FROM = Number(process.env.FROM ?? 1970)
const TO = Number(process.env.TO ?? new Date().getFullYear() - 1)
const CANDIDATES = 100
const PER_YEAR = 30
const MIN_FANS = Number(process.env.MIN_FANS ?? 300000)
const UA = { 'User-Agent': 'moments-build-script/1.0' }

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const cache = JSON.parse(await readFile(cacheFile, 'utf8').catch(() => '{}'))
const saveCache = () => writeFile(cacheFile, JSON.stringify(cache))

async function getJSON(url, opts = {}, tries = 4) {
  for (let i = 0; i < tries; i++) {
    try {
      const res = await fetch(url, { ...opts, headers: { ...UA, ...(opts.headers ?? {}) } })
      if (res.status === 429 || res.status >= 500) throw new Error(String(res.status))
      if (!res.ok) return null
      return await res.json()
    } catch (e) {
      await sleep(2000 * (i + 1))
    }
  }
  return null
}

// 1. Wikidata: the year's most written-about albums.
async function candidates(year) {
  const key = `wd2:${year}`
  if (cache[key]) return cache[key]
  const q = `SELECT ?album ?albumLabel ?artistLabel ?links ?article WHERE {
    ?album wdt:P31 wd:Q482994; wdt:P577 ?date; wikibase:sitelinks ?links; wdt:P175 ?artist.
    FILTER(?links >= 6)
    FILTER NOT EXISTS { ?album wdt:P31|wdt:P7937 ?form. FILTER(?form IN (wd:Q209939, wd:Q222910, wd:Q4176708, wd:Q1062466, wd:Q217199, wd:Q2031291)) }
    FILTER(?date >= "${year}-01-01T00:00:00Z"^^xsd:dateTime && ?date < "${year + 1}-01-01T00:00:00Z"^^xsd:dateTime)
    OPTIONAL { ?article schema:about ?album; schema:isPartOf <https://en.wikipedia.org/>. }
    SERVICE wikibase:label { bd:serviceParam wikibase:language "en". }
  } ORDER BY DESC(?links) LIMIT ${CANDIDATES * 2}`
  const url = 'https://query.wikidata.org/sparql?query=' + encodeURIComponent(q)
  const data = await getJSON(url, { headers: { Accept: 'application/sparql-results+json' } }, 3)
  if (!data) return []
  const seen = new Set()
  const list = []
  for (const b of data.results.bindings) {
    const id = b.album.value.split('/').pop()
    const title = b.albumLabel.value
    const artist = b.artistLabel.value
    if (seen.has(id) || /^Q\d+$/.test(title) || /^Q\d+$/.test(artist)) continue
    if (/christmas|greatest hits|best of|\blive\b|unplugged|soundtrack|collection|anthology|remix/i.test(title)) continue
    seen.add(id)
    const article = b.article?.value ? decodeURIComponent(b.article.value.split('/wiki/').pop()).replace(/_/g, ' ') : null
    list.push({ wd: id, title, artist, links: Number(b.links.value), article })
    if (list.length >= CANDIDATES) break
  }
  cache[key] = list
  await saveCache()
  return list
}

// 2. Deezer: the matching album, its fans, cover and most played track.
const norm = (s) => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/\(.*?\)|\[.*?\]/g, '').replace(/[^a-z0-9]+/g, ' ').trim()
let lastDeezer = 0
async function deezer(path) {
  const wait = 130 - (Date.now() - lastDeezer) // under 50 requests per 5 seconds
  if (wait > 0) await sleep(wait)
  lastDeezer = Date.now()
  const d = await getJSON('https://api.deezer.com' + path)
  return d && !d.error ? d : null
}

async function match(c, year) {
  const key = `dz7:${c.wd}`
  if (key in cache) return cache[key]
  const want = norm(c.title), who = norm(c.artist)
  // Same artist, and the same title once bracketed extras are ignored
  // ("Dookie (30th Anniversary Deluxe Edition)" is still Dookie).
  const fits = (a) => norm(a.artist.name) === who && norm(a.title) === want
  const hits = new Map()
  for (const q of [`artist:"${c.artist}" album:"${c.title}"`, `${c.artist} ${c.title}`]) {
    const s = await deezer(`/search/album?q=${encodeURIComponent(q)}&limit=25`)
    for (const a of s?.data ?? []) if (fits(a)) hits.set(a.id, a)
  }
  // Deezer counts plays per release. Of up to three editions (six when
  // self-titled), keep the one
  // whose best song is played most (the version people listen to), preferring
  // editions dated to the album's year. A self-titled album must match the
  // year, or Weezer's 1994 Blue Album turns into their 2001 Green one.
  const editions = []
  for (const h of [...hits.values()].slice(0, want === who ? 6 : 3)) {
    const a = await deezer(`/album/${h.id}`)
    const top = (a?.tracks?.data ?? []).filter((t) => t.readable !== false).sort((x, y) => y.rank - x.rank)[0]
    if (!a || !top) continue
    const y = Number((a.release_date ?? '').slice(0, 4))
    editions.push({ onYear: Math.abs(y - year) <= 1, found: { dz: a.id, artistId: a.artist?.id, cover: a.cover_xl ?? a.cover_big, track: top.id, song: top.title_short ?? top.title, plays: top.rank } })
  }
  const onYear = editions.filter((e) => e.onYear)
  const pool = onYear.length || want === who ? onYear : editions
  const best = pool.sort((x, y) => y.found.plays - x.found.plays)[0]
  cache[key] = best?.found ?? null
  return cache[key]
}

async function artistFans(id) {
  const key = `af:${id}`
  if (key in cache) return cache[key]
  const a = await deezer(`/artist/${id}`)
  cache[key] = a?.nb_fan ?? 0
  return cache[key]
}

// 4. Wikipedia: the critics' scores in the ratings box.
async function ratings(articles) {
  const todo = articles.filter((a) => !(`rt:${a}` in cache))
  for (let i = 0; i < todo.length; i += 40) {
    const batch = todo.slice(i, i + 40)
    const url = 'https://en.wikipedia.org/w/api.php?action=query&format=json&formatversion=2&prop=revisions&rvprop=content&rvslots=main&redirects=1&titles=' +
      encodeURIComponent(batch.join('|'))
    const d = await getJSON(url)
    const back = {}
    for (const r of d?.query?.redirects ?? []) back[r.to] = r.from
    for (const r of d?.query?.normalized ?? []) back[r.to] = r.from
    for (const p of d?.query?.pages ?? []) {
      const text = p.revisions?.[0]?.slots?.main?.content ?? ''
      let title = p.title
      while (back[title]) title = back[title]
      cache[`rt:${title}`] = reviewsFrom(text)
    }
    for (const a of batch) if (!(`rt:${a}` in cache)) cache[`rt:${a}`] = null
    await sleep(300)
  }
  await saveCache()
  const out = {}
  for (const a of articles) out[a] = cache[`rt:${a}`]
  return out
}

const GRADES = { 'A+': 10, A: 9.3, 'A-': 8.7, 'B+': 8, B: 7.3, 'B-': 6.7, 'C+': 6, C: 5.3, 'C-': 4.7, 'D+': 4, D: 3.3, 'D-': 2.7, E: 1, F: 1 }

/** One review's score on a 0–10 scale, or null if it isn't a plain score. */
function toTen(raw) {
  const v = raw.replace(/<ref[\s\S]*?(\/>|<\/ref>)/g, '').replace(/\u2212|–/g, '-').trim()
  let m = v.match(/\{\{\s*rating\s*\|\s*(\d+(?:\.\d+)?)\s*\|\s*(\d+)/i)
  if (m) return (Number(m[1]) / Number(m[2])) * 10
  m = v.match(/\{\{\s*rating-(\d+)\s*\|\s*(\d+(?:\.\d+)?)/i)
  if (m) return (Number(m[2]) / Number(m[1])) * 10
  m = v.match(/^(\d+(?:\.\d+)?)\s*\/\s*(\d+)/)
  if (m && Number(m[2]) > 0) return Math.min(10, (Number(m[1]) / Number(m[2])) * 10)
  m = v.match(/^\(?\s*([A-E][+-]?)\s*\)?$/) ?? v.match(/\{\{\s*grade\s*\|\s*([A-E][+-]?)/i)
  if (m && GRADES[m[1]] != null) return GRADES[m[1]]
  return null
}

function reviewsFrom(text) {
  const box = text.match(/\{\{\s*(Music|Album) ratings[\s\S]*?\n\}\}/i)?.[0]
  if (!box) return null
  const scores = []
  let pf = null
  for (const r of box.matchAll(/\|\s*rev(\d+)\s*=\s*([^\n]*)/gi)) {
    const v = box.match(new RegExp(`\\|\\s*rev${r[1]}score\\s*=\\s*([^\\n]*)`, 'i'))?.[1]
    if (!v) continue
    const n = toTen(v)
    if (n == null || Number.isNaN(n)) continue
    scores.push(n)
    if (/pitchfork/i.test(r[2]) && pf == null) pf = Math.round(n * 10) / 10
  }
  if (scores.length < 3) return pf != null ? { pf } : null
  const avg = scores.reduce((a, b) => a + b, 0) / scores.length
  return { cr: Math.round(avg * 10) / 10, n: scores.length, ...(pf != null ? { pf } : {}) }
}

// Deezer's most played edition is often a deluxe reissue with different
// artwork. Keep its song, but take the cover from a plain edition if one exists.
const EDITION = /deluxe|edition|remaster|anniversary|expanded|version|reissue|bonus/i
async function plainCover(a) {
  const key = `cv:${a.dz}`
  if (key in cache) return cache[key] ?? a.cover
  const album = await deezer(`/album/${a.dz}`)
  let cover = null
  if (album && EDITION.test(album.title)) {
    const want = norm(a.title), who = norm(a.artist)
    const s = await deezer(`/search/album?q=${encodeURIComponent(`artist:"${a.artist}" album:"${a.title}"`)}&limit=25`)
    const plain = (s?.data ?? []).find((h) => norm(h.artist.name) === who && norm(h.title) === want && !EDITION.test(h.title))
    cover = plain ? plain.cover_xl ?? plain.cover_big : null
  }
  cache[key] = cover
  return cover ?? a.cover
}

const curly = (s) => s.replace(/'/g, '’')

async function main() {
  // Wikidata is the slow part (up to a minute a year): ask for every year
  // first, four at a time.
  const years = []
  for (let y = FROM; y <= TO; y++) years.push(y)
  const queue = years.filter((y) => !cache[`wd2:${y}`]?.length)
  await Promise.all(Array.from({ length: 4 }, async () => {
    while (queue.length) {
      const y = queue.shift()
      const list = await candidates(y)
      console.log(`  wikidata ${y}: ${list.length}`)
    }
  }))
  const albums = []
  for (let year = FROM; year <= TO; year++) {
    const cands = await candidates(year)
    const matched = []
    for (const c of cands) {
      const m = await match(c, year)
      if (!m || !m.artistId) continue
      const fans = await artistFans(m.artistId)
      if (fans >= MIN_FANS) matched.push({ ...c, ...m, fans })
    }
    await saveCache()
    // Most played first, one album per artist per year.
    matched.sort((a, b) => b.plays - a.plays)
    const byArtist = new Map()
    for (const a of matched) if (!byArtist.has(norm(a.artist))) byArtist.set(norm(a.artist), a)
    const kept = [...byArtist.values()].slice(0, PER_YEAR)
    const reviews = await ratings(kept.map((a) => a.article).filter(Boolean))
    for (const a of kept) a.cover = await plainCover(a)
    for (const a of kept) {
      const r = (a.article && reviews[a.article]) || {}
      albums.push({
        id: a.dz, t: curly(a.title), a: curly(a.artist), y: year,
        c: a.cover, k: a.track, s: curly(a.song),
        ...(r.cr != null ? { cr: r.cr, n: r.n } : {}),
        ...(r.pf != null ? { pf: r.pf } : {}),
      })
    }
    const rated = albums.filter((x) => x.y === year && x.cr != null).length
    console.log(`${year}: ${cands.length} written about, ${matched.length} on Deezer by known artists, kept ${kept.length} (${rated} with a critics' score). Top: ${kept.slice(0, 5).map((a) => a.title).join(', ')}`)
  }
  await writeFile(out, JSON.stringify(albums))
  console.log(`Wrote ${albums.length} albums to src/albums.json`)
}

await main()
