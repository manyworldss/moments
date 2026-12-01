// Downloads the film stills listed in src/stills/index.json, for builds that
// start from git (the stills themselves are kept out of the public repo).
//
//   npm run fetch-stills
//
// No TMDB token needed: index.json already records each image's path, and
// TMDB's image server is public. Stills already on disk are left alone.
// To choose or change a still, use npm run stills, which updates index.json.
//
// If a still can't be fetched the build fails, so a deploy never goes out
// with stills missing; the live site stays on the last good version.
//
// This product uses the TMDB API but is not endorsed or certified by TMDB.

import { readFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const here = dirname(fileURLToPath(import.meta.url))
const dir = join(here, '..', 'src', 'stills')
const WIDTH = 1280 // match build-stills.mjs
const QUALITY = 74

const index = JSON.parse(await readFile(join(dir, 'index.json'), 'utf8'))
let fetched = 0
for (const [id, { file_path }] of Object.entries(index)) {
  const out = join(dir, `${id}.webp`)
  if (existsSync(out)) continue
  let res
  for (let tries = 1; ; tries++) {
    res = await fetch(`https://image.tmdb.org/t/p/w${WIDTH}${file_path}`).catch((e) => ({ ok: false, status: e.message }))
    if (res.ok || tries === 3) break
    await new Promise((r) => setTimeout(r, 2000 * tries))
  }
  if (!res.ok) {
    console.error(`${id}: couldn't fetch ${file_path} (${res.status})`)
    process.exit(1)
  }
  await sharp(Buffer.from(await res.arrayBuffer()))
    .resize({ width: WIDTH, withoutEnlargement: true })
    .webp({ quality: QUALITY })
    .toFile(out)
  fetched++
}
console.log(`stills: ${fetched} fetched, ${Object.keys(index).length - fetched} already here`)
