// Packs everything the iOS app needs into one content file, plus the media it
// points to, so both apps run on the same data.
//
//   npm run export-app
//
// Writes:
//   public/app/content.json   served at /app/content.json; the app fetches it
//                             so new moments arrive without an App Store update
//   public/app/stills|photos|maps/<id>.*   media the app loads by id
//   ../ios/Moments/Content/content.json    the copy built into the app, used
//                             until (or if) a fresh one can be fetched
//   ../ios/Moments/Content/world.json, saveone.json   built-in extras
//
// public/app is generated (see .gitignore); the iOS copy is committed so the
// iOS project builds on its own. Stills must be on disk first (npm run stills
// locally, npm run fetch-stills in a deploy).

import { copyFile, mkdir, readdir, readFile, rm, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const web = join(here, '..')
const root = join(web, '..')
const out = join(web, 'public', 'app')
const iosOut = join(root, 'ios', 'Moments', 'Content')
const json = async (p) => JSON.parse(await readFile(p, 'utf8'))

// Same crop anchors as src/stills.ts.
const STILL_FOCUS = { 'dune-part-two-liwa-2024': '50% 30%' }

const films = (await json(join(root, 'data', 'moments.json'))).map((m) => ({ ...m, kind: 'film' }))
const sports = await json(join(root, 'data', 'sports.json'))
const music = await json(join(root, 'data', 'music.json'))
const rotation = await json(join(root, 'data', 'rotation.json'))
const links = await json(join(web, 'src', 'links.json'))
const stillIndex = await json(join(web, 'src', 'stills', 'index.json'))
const photoIndex = await json(join(web, 'src', 'photos', 'index.json'))

// Drop fields only the build scripts use.
const moments = [...films, ...sports, ...music].map(({ llm_narrative_seed, ...m }) => m)

await rm(out, { recursive: true, force: true })
for (const d of ['stills', 'photos', 'maps']) await mkdir(join(out, d), { recursive: true })

const stills = {}
for (const [id, s] of Object.entries(stillIndex)) {
  const src = join(web, 'src', 'stills', `${id}.webp`)
  if (!existsSync(src)) throw new Error(`still missing for ${id}: run npm run stills or fetch-stills first`)
  await copyFile(src, join(out, 'stills', `${id}.webp`))
  stills[id] = { width: s.width, height: s.height, focus: STILL_FOCUS[id] ?? '50% 50%' }
}

const photos = {}
for (const [id, p] of Object.entries(photoIndex)) {
  await copyFile(join(web, 'src', 'photos', `${id}.webp`), join(out, 'photos', `${id}.webp`))
  const { file, ...rest } = p
  photos[id] = rest
}

// id → a short fingerprint of the file, so the app knows when its saved copy is stale.
const maps = {}
for (const f of (await readdir(join(web, 'src', 'maps'))).sort()) {
  if (!f.endsWith('.json')) continue
  const src = join(web, 'src', 'maps', f)
  await copyFile(src, join(out, 'maps', f))
  maps[f.replace(/\.json$/, '')] = createHash('sha1').update(await readFile(src)).digest('hex').slice(0, 10)
}

const content = {
  // Bumped on every export; the app keeps whichever copy is newer.
  version: new Date().toISOString(),
  start_date: rotation.start_date,
  order: rotation.order,
  moments,
  links,
  stills,
  photos,
  maps,
}
const text = JSON.stringify(content)
await writeFile(join(out, 'content.json'), text)
await mkdir(iosOut, { recursive: true })
await writeFile(join(iosOut, 'content.json'), text)
// Static extras built into the app: the dotted world for the map, and the
// Save one film and album lists. They rarely change, so they aren't fetched.
await copyFile(join(web, 'src', 'world.json'), join(iosOut, 'world.json'))
await copyFile(join(web, 'src', 'saveone.json'), join(iosOut, 'saveone.json'))
await copyFile(join(web, 'src', 'albums.json'), join(iosOut, 'albums.json')).catch(() => {})

console.log(
  `app content: ${moments.length} moments, ${Object.keys(stills).length} stills, ${Object.keys(photos).length} photos, ${Object.keys(maps).length} maps, ${Math.round(text.length / 1024)} KB`,
)
