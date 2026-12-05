// Builds the city maps from OpenStreetMap data.
//
//   npm run maps            build every moment listed in MAPS below
//   npm run maps -- <id>    build one
//
// Raw OSM responses are cached in scripts/.osm-cache/ so a rebuild doesn't
// hit the network. Delete a cache file to fetch fresh data.
//
// Output: src/maps/<moment-id>.json, one small file per moment, holding SVG
// path strings for land, water and streets. The app draws them in its own
// colours. No map service is ever called from the app itself.
//
// Map data © OpenStreetMap contributors, ODbL. The app shows that credit.

import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const root = join(here, '..', '..')
const cacheDir = join(here, '.osm-cache')
const outDir = join(here, '..', 'src', 'maps')

// Per-moment framing. `center` defaults to the moment's coordinates; set it
// when the map reads better framed around something else (the red dot always
// sits on the moment's real coordinates). `span` is width × height in km.
// `lite: true` leaves out residential streets (for very dense cities).
const MAPS = {
  'in-the-mood-for-love-hong-kong-2000': { center: [22.3, 114.172], span: [8, 5.6] },
  'sinners-clarksdale-2025': { span: [5, 3.5] },
  'drive-my-car-hiroshima-2021': { center: [34.398, 132.457], span: [9, 6.3] },
  'friday-los-angeles-1995': { span: [8, 5.6] },
  'superbad-glendale-2007': { span: [4, 2.8] },
  'the-harder-they-fall-redwood-2021': { span: [6, 4.2] },
  'kool-herc-bronx-1973': { span: [4, 2.8] },
  'do-the-right-thing-brooklyn-1989': { span: [3, 2.1] },
  'smith-carlos-mexico-city-1968': { span: [5, 3.5] },
  'beatles-rooftop-london-1969': { span: [2.4, 1.7], lite: true },
  'lost-in-translation-tokyo-2003': { span: [3, 2.1], lite: true },
  'maradona-mexico-city-1986': { span: [5, 3.5] },
  'boyz-n-the-hood-los-angeles-1991': { span: [4, 2.8] },
  'la-haine-chanteloup-les-vignes-1995': { span: [4, 2.8] },
  'city-of-god-rio-de-janeiro-1981': { span: [5, 3.5] },
  'moonlight-miami-2016': { span: [4, 2.8] },
  'parasite-seoul-2019': { span: [4, 2.8], lite: true },
  'chungking-express-hong-kong-1994': { span: [3.5, 2.45], lite: true },
  'before-sunrise-vienna-1994': { span: [4, 2.8], lite: true },
  'the-third-man-vienna-1949': { span: [4, 2.8] },
  'roman-holiday-rome-1953': { span: [4, 2.8], lite: true },
  'amelie-montmartre-1997': { span: [4, 2.8], lite: true },
  'taxi-driver-manhattan-1976': { span: [4, 2.8], lite: true },
  'rocky-philadelphia-1975': { span: [4, 2.8] },
  'the-battle-of-algiers-casbah-1957': { span: [4, 2.8], lite: true },
  'trainspotting-edinburgh-1996': { span: [4, 2.8], lite: true },
  'atlantics-dakar-2019': { span: [5, 3.5] },
  'slumdog-millionaire-mumbai-2008': { span: [5, 3.5], lite: true },
  'y-tu-mama-tambien-huatulco-1999': { span: [4, 2.8] },
  'marley-one-love-peace-kingston-1978': { span: [4, 2.8] },
  'hendrix-woodstock-bethel-1969': { span: [4, 2.8] },
  'aretha-amazing-grace-los-angeles-1972': { span: [3, 2.1] },
  'wattstax-los-angeles-1972': { span: [4, 2.8] },
  'johnny-cash-folsom-1968': { span: [4, 2.8] },
  'michael-jackson-moonwalk-pasadena-1983': { span: [3, 2.1] },
  'nirvana-unplugged-new-york-1993': { span: [4, 2.8], lite: true },
  'prince-super-bowl-miami-gardens-2007': { span: [4, 2.8] },
  'beyonce-coachella-indio-2018': { span: [5, 3.5] },
  'kendrick-lamar-super-bowl-new-orleans-2025': { span: [4, 2.8] },
  'fela-kalakuta-lagos-1977': { span: [5, 3.5] },
  'buena-vista-social-club-havana-1996': { span: [4, 2.8], lite: true },
  'amy-winehouse-glastonbury-pilton-2008': { span: [4, 2.8] },
  'biggie-ready-to-die-brooklyn-1994': { span: [5, 3.5] },
  'ali-flame-atlanta-1996': { span: [4, 2.8] },
  'jackie-robinson-brooklyn-1947': { span: [4, 2.8], lite: true },
  'mandela-springbok-johannesburg-1995': { span: [4, 2.8] },
  'cathy-freeman-sydney-2000': { span: [4, 2.8] },
  'miracle-on-ice-lake-placid-1980': { span: [4, 2.8] },
  'tiger-woods-augusta-1997': { span: [5, 3.5] },
  'jordan-the-shot-richfield-1989': { span: [5, 3.5] },
  'kobe-81-los-angeles-2006': { span: [4, 2.8], lite: true },
  'bolt-beijing-2008': { span: [4, 2.8] },
  'aguero-manchester-2012': { span: [4, 2.8] },
  'leicester-champions-leicester-2016': { span: [4, 2.8] },
  'cameroon-argentina-milan-1990': { span: [4, 2.8] },
  'suarez-handball-johannesburg-2010': { span: [4, 2.8] },
  'ronaldinho-ovation-madrid-2005': { span: [4, 2.8], lite: true },
  'senna-interlagos-sao-paulo-1991': { span: [5, 3.5] },
  'osaka-us-open-new-york-2018': { span: [4, 2.8] },
  'a-clockwork-orange-london-1971': { span: [8, 5.6], lite: true },
  'kill-bill-vol-1-tokyo-2003': { span: [8, 5.6] },
  'beasts-of-no-nation-west-africa-2015': { span: [30, 21] },
  'the-holdovers-boston-1970': { span: [8, 5.6], lite: true },
  'memories-of-murder-hwaseong-1986': { span: [8, 5.6], lite: true },
  'the-thing-antarctica-1982': { span: [6, 4.2], lite: true },
  'dmx-woodstock-rome-1999': { span: [9, 6.3] },
  'lauryn-hill-kingston-1998': { span: [8, 5.6] },
  'outkast-source-awards-new-york-1995': { span: [6, 4.2], lite: true },
  'wu-tang-staten-island-1993': { span: [8, 5.6], lite: true },
  'mobb-deep-queensbridge-1995': { span: [6, 4.2], lite: true },
  'fleetwood-mac-sausalito-1976': { span: [8, 5.6] },
  'sade-live-aid-wembley-1985': { span: [8, 5.6], lite: true },
  'mac-miller-pittsburgh-2011': { span: [6, 4.2], lite: true },
  'daft-punk-coachella-indio-2006': { span: [8, 5.6] },
  'frank-ocean-fallon-new-york-2012': { span: [5, 3.5], lite: true },
  'dangelo-voodoo-new-york-2000': { span: [5, 3.5], lite: true },
  'kate-bush-east-wickham-1985': { span: [6, 4.2], lite: true },
  'the-weeknd-house-of-balloons-toronto-2011': { span: [5, 3.5], lite: true },
  'leon-thomas-grammys-los-angeles-2024': { span: [6, 4.2], lite: true },
  'raye-brits-london-2024': { span: [6, 4.2], lite: true },
  'steve-lacy-compton-2017': { span: [6, 4.2], lite: true },
  'madvillainy-los-angeles-2004': { span: [8, 5.6], lite: true },
  'khruangbin-burton-2015': { span: [8, 5.6] },
  'tame-impala-currents-fremantle-2015': { span: [6, 4.2] },
  'dune-wadi-rum-2021': { span: [14, 9.8] },
  'dune-part-two-liwa-2024': { span: [16, 11.2] },
  'jesse-owens-berlin-1936': { center: [52.512, 13.27], span: [8, 5.6], lite: true },
  'rumble-in-the-jungle-kinshasa-1974': { span: [9, 6.3], lite: true },
  'andres-escobar-medellin-1994': { span: [8, 5.6], lite: true },
  'drogba-plea-abidjan-2005': { span: [9, 6.3], lite: true },
  'etoo-zaragoza-2006': { span: [6, 4.2], lite: true },
  'istanbul-final-istanbul-2005': { span: [8, 5.6], lite: true },
  'beckham-red-card-saint-etienne-1998': { span: [6, 4.2] },
  'brazil-germany-belo-horizonte-2014': { span: [8, 5.6], lite: true },
  'messi-world-cup-lusail-2022': { span: [8, 5.6] },
  'dani-alves-banana-villarreal-2014': { span: [4, 2.8] },
}

const W = 600 // viewBox width; height follows the span's aspect
const OVERPASS = 'https://overpass-api.de/api/interpreter'

const MAJOR = new Set(['motorway', 'trunk', 'primary', 'secondary', 'motorway_link', 'trunk_link', 'primary_link'])
const MINOR = new Set(['tertiary', 'secondary_link', 'tertiary_link', 'residential', 'unclassified', 'living_street', 'pedestrian'])

// ── Fetch ────────────────────────────────────────────────

const bboxOf = (bbox) => bbox.map((v) => v.toFixed(5)).join(',')

async function overpass(id, bbox) {
  return fetchOverpass(
    `${id}.json`,
    `[out:json][timeout:180][bbox:${bboxOf(bbox)}];
(
  way["natural"="coastline"];
  way["natural"="water"]; relation["natural"="water"];
  way["waterway"="riverbank"]; relation["waterway"="riverbank"];
  way["highway"~"^(${[...MAJOR, ...MINOR].join('|')})$"];
  way["railway"="rail"];
);
out geom;`,
  )
}

// Landmarks inside the frame: parks, stadiums and notable named places
// (ones with a Wikidata entry), for the guess's first clue.
async function overpassLandmarks(id, bbox) {
  return fetchOverpass(
    `${id}.landmarks.json`,
    `[out:json][timeout:180][bbox:${bboxOf(bbox)}];
(
  way["leisure"="park"]["name"]; relation["leisure"="park"]["name"];
  way["leisure"="stadium"]; relation["leisure"="stadium"];
  way["aeroway"="aerodrome"];
  nwr["wikidata"]["name"]["tourism"~"^(attraction|museum)$"];
  nwr["wikidata"]["name"]["historic"~"^(monument|memorial|castle|fort|palace)$"];
  nwr["wikidata"]["name"]["leisure"="stadium"];
  nwr["wikidata"]["name"]["man_made"~"^(tower|lighthouse|bridge)$"];
  nwr["wikidata"]["name"]["amenity"~"^(place_of_worship|university)$"];
);
out geom;`,
  )
}

// The zoomed-out view, for the guess's last clue: coast, big roads, rivers,
// named lakes and the towns around.
async function overpassWide(id, bbox) {
  return fetchOverpass(
    `${id}.wide.json`,
    `[out:json][timeout:180][bbox:${bboxOf(bbox)}];
(
  way["natural"="coastline"];
  way["highway"~"^(motorway|trunk)$"];
  way["waterway"="river"];
  way["natural"="water"]["name"]; relation["natural"="water"]["name"];
  node["place"~"^(city|town)$"]["name"];
);
out geom;`,
  )
}

async function fetchOverpass(name, query) {
  const file = join(cacheDir, name)
  if (existsSync(file)) return JSON.parse(await readFile(file, 'utf8'))

  for (let attempt = 1, wait = 10; attempt <= 6; attempt++, wait *= 2) {
    const res = await fetch(OVERPASS, {
      method: 'POST',
      headers: { 'User-Agent': 'moments-map-build/0.1', 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ data: query }),
    })
    if (res.ok) {
      const json = await res.json()
      await mkdir(cacheDir, { recursive: true })
      await writeFile(file, JSON.stringify(json))
      return json
    }
    console.log(`  overpass ${res.status}, retrying in ${wait}s (${attempt}/6)`)
    await new Promise((r) => setTimeout(r, wait * 1000))
  }
  throw new Error('Overpass kept failing. Try again later.')
}

// ── Geometry helpers ─────────────────────────────────────

const key = (p) => `${p.lat},${p.lon}`

// Join ways that share endpoints into longer chains. Keeps direction when the
// ways agree (coastlines always do); flips a way when it must.
function joinWays(ways, { flip = true } = {}) {
  const chains = ways.map((w) => [...w])
  let merged = true
  while (merged) {
    merged = false
    outer: for (let i = 0; i < chains.length; i++) {
      const a = chains[i]
      if (key(a[0]) === key(a.at(-1))) continue
      for (let j = 0; j < chains.length; j++) {
        if (i === j) continue
        const b = chains[j]
        if (key(b[0]) === key(b.at(-1))) continue
        if (key(a.at(-1)) === key(b[0])) a.push(...b.slice(1))
        else if (key(b.at(-1)) === key(a[0])) a.unshift(...b.slice(0, -1))
        else if (flip && key(a.at(-1)) === key(b.at(-1))) a.push(...b.slice(0, -1).reverse())
        else if (flip && key(a[0]) === key(b[0])) a.unshift(...b.slice(1).reverse())
        else continue
        chains.splice(j, 1)
        merged = true
        break outer
      }
    }
  }
  return chains
}

// Liang–Barsky: clip a polyline to the rect, returning the pieces inside.
function clipPolyline(pts, w, h) {
  const pieces = []
  let cur = null
  for (let i = 0; i < pts.length - 1; i++) {
    const seg = clipSegment(pts[i], pts[i + 1], w, h)
    if (!seg) {
      if (cur) {
        pieces.push(cur)
        cur = null
      }
      continue
    }
    const [p, q, enteredMidway, leftMidway] = seg
    if (!cur || enteredMidway) {
      if (cur) pieces.push(cur)
      cur = [p]
    }
    cur.push(q)
    if (leftMidway) {
      pieces.push(cur)
      cur = null
    }
  }
  if (cur) pieces.push(cur)
  return pieces
}

function clipSegment([x0, y0], [x1, y1], w, h) {
  const dx = x1 - x0
  const dy = y1 - y0
  let t0 = 0
  let t1 = 1
  for (const [p, q] of [[-dx, x0], [dx, w - x0], [-dy, y0], [dy, h - y0]]) {
    if (p === 0) {
      if (q < 0) return null
      continue
    }
    const r = q / p
    if (p < 0) { if (r > t1) return null; if (r > t0) t0 = r }
    else { if (r < t0) return null; if (r < t1) t1 = r }
  }
  return [[x0 + t0 * dx, y0 + t0 * dy], [x0 + t1 * dx, y0 + t1 * dy], t0 > 0, t1 < 1]
}

// Douglas–Peucker simplification.
function simplify(pts, tol) {
  if (pts.length < 3) return pts
  const keep = new Uint8Array(pts.length)
  keep[0] = keep[pts.length - 1] = 1
  const stack = [[0, pts.length - 1]]
  while (stack.length) {
    const [a, b] = stack.pop()
    const [ax, ay] = pts[a]
    const [bx, by] = pts[b]
    const len = Math.hypot(bx - ax, by - ay)
    let max = 0
    let idx = -1
    for (let i = a + 1; i < b; i++) {
      // A closed ring starts and ends on the same point, so there's no line to
      // measure from; use the distance to that point, or every ring collapses.
      const d = len
        ? Math.abs((bx - ax) * (ay - pts[i][1]) - (ax - pts[i][0]) * (by - ay)) / len
        : Math.hypot(pts[i][0] - ax, pts[i][1] - ay)
      if (d > max) {
        max = d
        idx = i
      }
    }
    if (max > tol) {
      keep[idx] = 1
      stack.push([a, idx], [idx, b])
    }
  }
  return pts.filter((_, i) => keep[i])
}

const r1 = (v) => Math.round(v * 10) / 10
function pathD(lines, close = false) {
  return lines
    .filter((l) => l.length > 1)
    .map((l) => 'M' + l.map(([x, y]) => `${r1(x)} ${r1(y)}`).join('L') + (close ? 'Z' : ''))
    .join('')
}

// Is a point on the rect's edge? Returns its clockwise perimeter position.
function perimeterT([x, y], w, h) {
  const e = 0.01
  if (y <= e) return x
  if (x >= w - e) return w + y
  if (y >= h - e) return w + h + (w - x)
  return 2 * w + h + (h - y)
}

// Coastline pieces run with land on the right (in screen space, y down).
// Close each into sea polygons by walking the frame clockwise.
function seaPolygons(pieces, w, h) {
  const P = 2 * (w + h)
  const corners = [[0, 0, 0], [w, w, 0], [w + h, w, h], [2 * w + h, 0, h]]
  const items = pieces.map((pts) => ({ pts, tin: perimeterT(pts[0], w, h), tout: perimeterT(pts.at(-1), w, h) }))
  const used = new Set()
  const polys = []
  for (const start of items) {
    if (used.has(start)) continue
    used.add(start)
    const ring = [...start.pts]
    let cur = start
    for (let guard = 0; guard < items.length + 1; guard++) {
      let best = null
      let bestD = Infinity
      for (const it of items) {
        if (used.has(it) && it !== start) continue
        const d = (((it.tin - cur.tout) % P) + P) % P
        if (d < bestD) {
          bestD = d
          best = it
        }
      }
      // Frame corners passed between cur.tout and best.tin, clockwise.
      corners
        .map(([ct, cx, cy]) => [(((ct - cur.tout) % P) + P) % P, cx, cy])
        .filter(([d]) => d > 0 && d < bestD)
        .sort((a, b) => a[0] - b[0])
        .forEach(([, cx, cy]) => ring.push([cx, cy]))
      if (best === start) break
      used.add(best)
      ring.push(...best.pts)
      cur = best
    }
    polys.push(ring)
  }
  return polys
}

// Long landmark names run off the map; keep the first few words.
const short = (n) => (n.length <= 26 ? n : n.slice(0, 25).replace(/\s+\S*$/, '') + '…')

// ── Build one map ────────────────────────────────────────

async function build(id, moments) {
  const moment = moments.find((m) => m.id === id)
  if (!moment) throw new Error(`No moment ${id}`)
  const cfg = MAPS[id] ?? {}
  const [dotLat, dotLon] = moment.primary_location.coordinates
  const [lat0, lon0] = cfg.center ?? [dotLat, dotLon]
  const [spanW, spanH] = cfg.span ?? [8, 5.6]
  const H = Math.round((W * spanH) / spanW)
  // `lite` drops residential streets for very dense cities, to keep the file small.
  const minorSet = cfg.lite ? new Set(['tertiary', 'secondary_link', 'tertiary_link']) : MINOR

  const kmPerDegLat = 110.574
  const kmPerDegLon = 111.32 * Math.cos((lat0 * Math.PI) / 180)
  const pxPerKm = W / spanW
  const project = (p) => [W / 2 + (p.lon - lon0) * kmPerDegLon * pxPerKm, H / 2 - (p.lat - lat0) * kmPerDegLat * pxPerKm]

  // Fetch a bit beyond the frame so coastlines reach its edges.
  const padLat = (spanH * 0.75) / kmPerDegLat
  const padLon = (spanW * 0.75) / kmPerDegLon
  const bbox = [lat0 - padLat, lon0 - padLon, lat0 + padLat, lon0 + padLon]
  console.log(`${id}: fetching`)
  const osm = await overpass(id, bbox)

  const coast = []
  const water = [] // [outerRings[], innerRings[]]
  const major = []
  const minor = []
  const rail = []
  const named = [] // [name, geometry, major?]

  for (const el of osm.elements) {
    const t = el.tags ?? {}
    if (el.type === 'way' && el.geometry) {
      if (t.natural === 'coastline') coast.push(el.geometry)
      else if (t.natural === 'water' || t.waterway === 'riverbank') water.push([[el.geometry], []])
      else if (MAJOR.has(t.highway)) major.push(el.geometry)
      else if (minorSet.has(t.highway)) minor.push(el.geometry)
      const street = t['name:en'] ?? t.name
      if (street && !t.tunnel && (MAJOR.has(t.highway) || minorSet.has(t.highway)) && !t.highway.endsWith('_link')) named.push([street, el.geometry, MAJOR.has(t.highway)])
      else if (t.railway === 'rail' && !t.tunnel) rail.push(el.geometry)
    } else if (el.type === 'relation' && el.members) {
      const outer = el.members.filter((m) => m.type === 'way' && m.role !== 'inner' && m.geometry).map((m) => m.geometry)
      const inner = el.members.filter((m) => m.type === 'way' && m.role === 'inner' && m.geometry).map((m) => m.geometry)
      water.push([joinWays(outer), joinWays(inner)])
    }
  }

  const tol = 0.35
  const inside = ([x, y]) => x >= 0 && x <= W && y >= 0 && y <= H

  // Coastline → sea polygons + islands.
  const coastChains = joinWays(coast, { flip: false })
  const pieces = []
  const islands = []
  for (const chain of coastChains) {
    const pts = chain.map(project)
    const closed = key(chain[0]) === key(chain.at(-1))
    if (closed && pts.every(inside)) {
      islands.push(simplify(pts, tol))
      continue
    }
    for (const piece of clipPolyline(pts, W, H)) {
      // A piece must start and end on the frame. If the data stops short
      // inside the frame, skip it rather than draw a wrong sea.
      const onEdge = (p) => p[0] <= 0.01 || p[0] >= W - 0.01 || p[1] <= 0.01 || p[1] >= H - 0.01
      if (onEdge(piece[0]) && onEdge(piece.at(-1))) pieces.push(simplify(piece, tol))
      else console.log('  skipped a coastline piece that ends inside the frame')
    }
  }
  const sea = seaPolygons(pieces, W, H)
  const baseIsSea = pieces.length === 0 && islands.length > 0

  // Lakes and rivers (drawn even-odd so inner rings punch holes).
  const lakeRings = []
  for (const [outers, inners] of water) {
    for (const ring of [...outers, ...inners]) {
      const pts = ring.map(project)
      if (pts.length < 4) continue
      const xs = pts.map((p) => p[0])
      const ys = pts.map((p) => p[1])
      if (Math.max(...xs) < 0 || Math.min(...xs) > W || Math.max(...ys) < 0 || Math.min(...ys) > H) continue
      lakeRings.push(simplify(pts, tol))
    }
  }

  const lines = (ways) => ways.flatMap((w) => clipPolyline(w.map(project), W, H)).map((l) => simplify(l, tol))

  const out = {
    id,
    width: W,
    height: H,
    base: baseIsSea ? 'sea' : 'land',
    sea: pathD(sea, true),
    land: pathD(islands, true),
    water: pathD(lakeRings, true),
    major: pathD(lines(major)),
    minor: pathD(lines(minor)),
    rail: pathD(lines(rail)),
    dot: project({ lat: dotLat, lon: dotLon }).map(r1),
    attribution: '© OpenStreetMap contributors',
  }

  // Street names: for each named street, up to six of its straight
  // stretches in the frame, spread out (middle, angle, length), so the app can
  // write the name along whichever is on screen, and show more names as you
  // zoom in. Major roads first, then the longest.
  const stretches = new Map()
  for (const [name, geom, isMajor] of named) {
    if (!/^[\p{Script=Latin}\p{N}\p{P}\p{Zs}\p{S}]+$/u.test(name) || !/[A-Za-z]/.test(name)) continue
    if (!stretches.has(name)) stretches.set(name, [])
    for (const piece of clipPolyline(geom.map(project), W, H)) {
      const pts = simplify(piece, 1.2)
      for (let i = 1; i < pts.length; i++) {
        const [x0, y0] = pts[i - 1], [x1, y1] = pts[i]
        const len = Math.hypot(x1 - x0, y1 - y0)
        if (len < 10) continue
        let a = (Math.atan2(y1 - y0, x1 - x0) * 180) / Math.PI
        if (a > 90) a -= 180
        if (a < -90) a += 180 // keep the writing upright
        stretches.get(name).push({ name, x: r1((x0 + x1) / 2), y: r1((y0 + y1) / 2), a: Math.round(a), len: r1(len), major: isMajor ? 1 : 0 })
      }
    }
  }
  const streets = []
  for (const list of stretches.values()) {
    list.sort((p, q) => q.major - p.major || q.len - p.len)
    const kept = []
    for (const s of list) {
      if (kept.length >= 6) break
      if (kept.every((k) => Math.hypot(k.x - s.x, k.y - s.y) > 60)) kept.push(s)
    }
    streets.push(...kept)
  }
  out.streets = streets.sort((p, q) => q.major - p.major || q.len - p.len).slice(0, 600)

  // ── Clue 1: landmarks inside the frame ──
  const lm = await overpassLandmarks(id, bbox)
  const parks = []
  const stadiums = []
  const spots = []
  const ringsOf = (el) =>
    el.type === 'way'
      ? [el.geometry]
      : (el.members ?? []).filter((m) => m.type === 'way' && m.role !== 'inner' && m.geometry).map((m) => m.geometry)
  for (const el of lm.elements) {
    const t = el.tags ?? {}
    const rings = el.geometry || el.members ? joinWays(ringsOf(el).filter(Boolean)) : []
    const projected = rings.map((r) => r.map(project)).filter((r) => r.length > 3)
    if (t.leisure === 'park') projected.forEach((r) => parks.push(simplify(r, tol)))
    if (t.leisure === 'stadium' || t.aeroway === 'aerodrome') projected.forEach((r) => stadiums.push(simplify(r, tol)))
    if (t.wikidata && t.name) {
      const pts = el.type === 'node' ? [project(el)] : projected.flat()
      if (!pts.length) continue
      const x = pts.reduce((a, p) => a + p[0], 0) / pts.length
      const y = pts.reduce((a, p) => a + p[1], 0) / pts.length
      if (x < 12 || x > W - 12 || y < 12 || y > H - 12) continue
      // What a visitor would recognise first. Castles, forts, palaces,
      // monuments, towers and lighthouses; then sights, museums, parks and
      // stadiums; then statues and plaques (memorials drawn as a single point),
      // bridges and universities; churches last. Without a Wikipedia article
      // (in any language: OSM links the local one), further down. Bigger
      // footprint on the map, further up.
      const point = el.type === 'node'
      const weight =
        t.historic === 'memorial' ? (point ? 3 : 1)
        : t.historic || (t.man_made && t.man_made !== 'bridge') ? 0
        : t.tourism || t.leisure === 'park' || t.leisure === 'stadium' ? 1
        : t.man_made || t.amenity === 'university' ? 3
        : 4
      const area = projected.reduce((a, r) => a + Math.abs(r.reduce((s, p, i) => { const q = r[(i + 1) % r.length]; return s + p[0] * q[1] - q[0] * p[1] }, 0)) / 2, 0)
      const rank = weight + (t.wikipedia ? 0 : 2.5) - Math.min(1, area / 4000)
      // A name the player can't read is no clue, and half a name ("Balcom BMW
      // 広島総合グランド") is worse: Latin script only, accents allowed.
      const label = t['name:en'] ?? t.name
      if (!/^[\p{Script=Latin}\p{N}\p{P}\p{Zs}\p{S}]+$/u.test(label) || !/[A-Za-z]/.test(label)) continue
      spots.push({ x: r1(x), y: r1(y), name: short(label), rank })
    }
  }
  // A few, spread out, best-known first.
  spots.sort((a, b) => a.rank - b.rank)
  const kept = []
  for (const sp of spots) {
    if (kept.length >= 7) break
    if (kept.some((k) => Math.hypot(k.x - sp.x, k.y - sp.y) < 60)) continue
    if (Math.hypot(sp.x - out.dot[0], sp.y - out.dot[1]) < 24) continue
    kept.push(sp)
  }
  out.parks = pathD(parks.map((r) => simplify(r, 0.8)), true)
  out.stadiums = pathD(stadiums, true)
  out.landmarks = kept.map(({ x, y, name }) => ({ x, y, name }))

  // ── Clue 2: the zoomed-out view, same shape, ZOOM times wider ──
  const ZOOM = Math.max(5, 40 / spanW)
  const wpx = W / (spanW * ZOOM)
  const wproject = (p) => [W / 2 + (p.lon - lon0) * kmPerDegLon * wpx, H / 2 - (p.lat - lat0) * kmPerDegLat * wpx]
  const wbbox = [lat0 - padLat * ZOOM, lon0 - padLon * ZOOM, lat0 + padLat * ZOOM, lon0 + padLon * ZOOM]
  const wide = await overpassWide(id, wbbox)
  const wcoast = []
  const wroads = []
  const wrivers = []
  const wlakes = []
  const places = []
  const here = (moment.primary_location.city ?? '').replace(/\s*\(.*\)/, '').split(',')[0].trim().toLowerCase()
  for (const el of wide.elements) {
    const t = el.tags ?? {}
    if (el.type === 'node' && t.place) {
      const [x, y] = wproject(el)
      if (x < 20 || x > W - 20 || y < 14 || y > H - 14) continue
      const name = t['name:en'] ?? t.name
      // Never name the answer, or anything inside the close-up frame.
      const inFrame = Math.abs(x - W / 2) < W / ZOOM / 2 + 6 && Math.abs(y - H / 2) < H / ZOOM / 2 + 6
      if (inFrame || name.toLowerCase().includes(here) || (t.name ?? '').toLowerCase().includes(here)) continue
      places.push({ x: r1(x), y: r1(y), name, big: t.place === 'city', pop: Number(t.population) || 0 })
    } else if (el.type === 'way' && el.geometry) {
      if (t.natural === 'coastline') wcoast.push(el.geometry)
      else if (t.highway) wroads.push(el.geometry)
      else if (t.waterway === 'river') wrivers.push(el.geometry)
      else if (t.natural === 'water') wlakes.push(el.geometry.map(wproject))
    } else if (el.type === 'relation' && t.natural === 'water') {
      joinWays(ringsOf(el)).forEach((r) => wlakes.push(r.map(wproject)))
    }
  }
  const wpieces = []
  const wislands = []
  for (const chain of joinWays(wcoast, { flip: false })) {
    const pts = chain.map(wproject)
    if (key(chain[0]) === key(chain.at(-1)) && pts.every(inside)) {
      wislands.push(simplify(pts, 0.6))
      continue
    }
    for (const piece of clipPolyline(pts, W, H)) {
      const onEdge = (p) => p[0] <= 0.01 || p[0] >= W - 0.01 || p[1] <= 0.01 || p[1] >= H - 0.01
      if (onEdge(piece[0]) && onEdge(piece.at(-1))) wpieces.push(simplify(piece, 0.6))
    }
  }
  places.sort((a, b) => Number(b.big) - Number(a.big) || b.pop - a.pop)
  const labels = []
  for (const p of places) {
    if (labels.length >= 7) break
    if (labels.some((l) => Math.abs(l.x - p.x) < 110 && Math.abs(l.y - p.y) < 26)) continue
    labels.push({ x: p.x, y: p.y, name: p.name })
  }
  const wlines = (ways) => ways.flatMap((w) => clipPolyline(w.map(wproject), W, H)).map((l) => simplify(l, 2.5))
  out.wide = {
    zoom: r1(ZOOM),
    base: wpieces.length === 0 && wislands.length > 0 ? 'sea' : 'land',
    sea: pathD(seaPolygons(wpieces, W, H), true),
    land: pathD(wislands, true),
    water: pathD(wlakes.filter((r) => r.length > 3).map((r) => simplify(r, 2.5)), true),
    roads: pathD(wlines(wroads)),
    rivers: pathD(wlines(wrivers)),
    places: labels,
    dot: wproject({ lat: dotLat, lon: dotLon }).map(r1),
  }

  await mkdir(outDir, { recursive: true })
  const file = join(outDir, `${id}.json`)
  const text = JSON.stringify(out)
  await writeFile(file, text + '\n')
  console.log(`  wrote src/maps/${id}.json (${(text.length / 1024).toFixed(0)} KB)`)
}

const moments = [
  ...JSON.parse(await readFile(join(root, 'data', 'moments.json'), 'utf8')),
  ...JSON.parse(await readFile(join(root, 'data', 'sports.json'), 'utf8')),
  ...JSON.parse(await readFile(join(root, 'data', 'music.json'), 'utf8')),
]
const only = process.argv.slice(2)
for (const id of only.length ? only : Object.keys(MAPS)) await build(id, moments)
