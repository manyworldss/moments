// Downloads one photo for each sport moment from Wikimedia Commons.
//
//   npm run photos            fetch every pick that isn't on disk yet
//   npm run photos -- <id>    fetch (or refetch) one
//
// Every pick is public domain or under a Creative Commons licence, so the
// files are kept in git. The licence asks for credit, so index.json records
// the photographer, licence and source page, and the app shows them under
// the photo. To change a photo, change its file name in PICKS and refetch.

import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const here = dirname(fileURLToPath(import.meta.url))
const outDir = join(here, '..', 'src', 'photos')
const indexPath = join(outDir, 'index.json')

// moment id → Commons file name, plus where to anchor the crop and a short caption.
const PICKS = {
  'jackie-robinson-brooklyn-1947': {"file": "Jackie Robinson in 1947.jpg", "focus": "50% 30%", "caption": "Jackie Robinson with the Brooklyn Dodgers, April 1947. Photo: John Rooney"},
  'cathy-freeman-sydney-2000': {"file": "Cathy Freeman 2000 olympics.jpg", "focus": "40% 40%", "caption": "Cathy Freeman on the track after the 400 metres final, 25 September 2000. Photo: Ian @ ThePaperboy.com, CC BY-SA 2.0"},
  'smith-carlos-mexico-city-1968': { file: 'John Carlos, Tommie Smith, Peter Norman 1968cr.jpg', focus: '50% 35%', caption: 'Norman, Smith and Carlos on the podium, 16 October 1968' },
  'jesse-owens-berlin-1936': { file: 'Luz Long and Jesse Owens.png', focus: '50% 30%', caption: 'Luz Long and Jesse Owens in Berlin, 1936' },
  'rumble-in-the-jungle-kinshasa-1974': { file: 'Muhammad Ali watching George Foreman on the canvas.jpg', caption: 'Ali watches Foreman go down in the eighth round' },
  'brazil-germany-belo-horizonte-2014': { file: 'Brazil vs Germany, in Belo Horizonte 12.jpg', caption: 'Brazil and Germany in Belo Horizonte, 8 July 2014' },
  'messi-world-cup-lusail-2022': { file: 'Argentina 3-3 Francia - Copa Mundial 2022 - Messi patea un penal.jpg', caption: 'Messi takes a penalty in the final' },
  'istanbul-final-istanbul-2005': { file: '2005 Champions League trophy in Anfield museum.jpg', focus: '50% 40%', caption: 'The 2005 trophy, now in the museum at Anfield' },
  'drogba-plea-abidjan-2005': { file: 'FIFA World Cup 2006 - SCG vs CIV.jpg', caption: 'Côte d’Ivoire at their first World Cup, 2006' },
  'beckham-red-card-saint-etienne-1998': { file: '1999 FA Cup Final Beckham corner.jpg', caption: 'Beckham a year later, at the 1999 FA Cup final' },
  'etoo-zaragoza-2006': { file: 'La Romareda 60 años.jpg', caption: 'La Romareda, Zaragoza' },
  'dani-alves-banana-villarreal-2014': { file: 'El Madrigal Stadium 02.jpg', caption: 'El Madrigal, Villarreal' },
}

const WIDTH = 1280
const QUALITY = 76
const UA = { 'User-Agent': 'MomentsPhotoBuilder/0.1 (personal project)' }
const strip = (s = '') => s.replace(/<[^>]+>/g, '').replace(/\s+/g, ' ').trim()

async function commons(file) {
  const u = new URL('https://commons.wikimedia.org/w/api.php')
  const q = { action: 'query', format: 'json', titles: `File:${file}`, prop: 'imageinfo', iiprop: 'url|extmetadata', iiurlwidth: String(WIDTH) }
  Object.entries(q).forEach(([k, v]) => u.searchParams.set(k, v))
  for (let t = 1; ; t++) {
    const res = await fetch(u, { headers: UA })
    const text = await res.text()
    try {
      const page = Object.values(JSON.parse(text).query.pages)[0]
      if (!page.imageinfo) throw new Error(`not found on Commons: ${file}`)
      return page.imageinfo[0]
    } catch (e) {
      if (t >= 4 || String(e.message).startsWith('not found')) throw e
      await new Promise((r) => setTimeout(r, 4000 * t)) // Commons asks callers to slow down
    }
  }
}

async function main() {
  await mkdir(outDir, { recursive: true })
  const index = existsSync(indexPath) ? JSON.parse(await readFile(indexPath, 'utf8')) : {}
  const only = process.argv.slice(2)

  for (const [id, pick] of Object.entries(PICKS)) {
    const out = join(outDir, `${id}.webp`)
    if (only.length ? !only.includes(id) : existsSync(out) && index[id]?.file === pick.file) continue
    const ii = await commons(pick.file)
    const m = ii.extmetadata ?? {}
    const res = await fetch(ii.thumburl ?? ii.url, { headers: UA })
    if (!res.ok) throw new Error(`image ${res.status} for ${pick.file}`)
    const info = await sharp(Buffer.from(await res.arrayBuffer()))
      .resize({ width: WIDTH, withoutEnlargement: true })
      .webp({ quality: QUALITY })
      .toFile(out)
    index[id] = {
      file: pick.file,
      caption: pick.caption,
      focus: pick.focus,
      author: strip(m.Artist?.value).replace(/^(Unknown author)+$/, 'Unknown photographer') || 'Unknown photographer',
      license: strip(m.LicenseShortName?.value),
      license_url: m.LicenseUrl?.value,
      source: ii.descriptionurl,
      width: info.width,
      height: info.height,
    }
    console.log(`${id}: ${pick.file}, ${index[id].license}, ${Math.round(info.size / 1024)} KB`)
    await new Promise((r) => setTimeout(r, 1500))
  }

  const sorted = Object.fromEntries(Object.entries(index).sort(([a], [b]) => a.localeCompare(b)))
  await writeFile(indexPath, JSON.stringify(sorted, null, 2) + '\n')
}

main().catch((e) => {
  console.error(e.message)
  process.exit(1)
})
