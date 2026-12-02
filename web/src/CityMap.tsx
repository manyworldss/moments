import { useEffect, useId, useState, type CSSProperties } from 'react'

/** One city map, built by scripts/build-maps.mjs from OpenStreetMap data. */
export type MapData = {
  id: string
  width: number
  height: number
  base: 'land' | 'sea'
  sea: string
  land: string
  water: string
  major: string
  minor: string
  rail: string
  dot: [number, number]
  attribution: string
  // Clue layers (older map files may not have them).
  parks?: string
  stadiums?: string
  landmarks?: { x: number; y: number; name: string }[]
  wide?: {
    zoom: number
    base: 'land' | 'sea'
    sea: string
    land: string
    water: string
    roads: string
    rivers: string
    places: { x: number; y: number; name: string }[]
    dot: [number, number]
  }
}

/**
 * How much the map gives away.
 *   bare       streets, parks, water, stadiums and famous places, no names
 *              (the guess, before any miss)
 *   landmarks  the same with the famous places named, the answer's own name
 *              blanked out of them (after one miss)
 *   wide       zoomed out, with the towns around (never the answer)
 *   full       everything named (once the place is known)
 */
export type MapDetail = 'bare' | 'landmarks' | 'wide' | 'full'

// Each map is its own chunk, fetched only when its moment is shown.
const maps = import.meta.glob<MapData>('./maps/*.json', { import: 'default' })
const W = 600
const H = 420

type Props = {
  momentId: string
  label: string
  detail?: MapDetail
  /** Words blanked out of landmark names at the 'landmarks' level: the answer's city and country. */
  hide?: string[]
}

/** "Hiroshima Castle" with hide ["Hiroshima"] → "▢▢▢ Castle". */
function blank(name: string, hide: string[]): string {
  return hide.reduce((n, word) => {
    if (word.length < 3) return n
    const w = word.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
    return n.replace(new RegExp(`(^|[^\\p{L}])${w}(?=$|[^\\p{L}])`, 'giu'), '$1▢▢▢')
  }, name)
}

export function CityMap({ momentId, label, detail = 'full', hide = [] }: Props) {
  const loader = maps[`./maps/${momentId}.json`]
  const gridId = `grid-${useId().replace(/:/g, '')}`
  const [loaded, setLoaded] = useState<MapData | null>(null)
  const data = loaded?.id === momentId ? loaded : null

  useEffect(() => {
    let live = true
    loader?.().then((d) => {
      if (live) setLoaded(d)
    })
    return () => {
      live = false
    }
  }, [loader])

  const w = data?.width ?? W
  const h = data?.height ?? H

  return (
    <figure className="citymap">
      <svg
        className={`citymap__svg${data ? ' is-drawn' : ''}`}
        viewBox={`0 0 ${w} ${h}`}
        role="img"
        aria-label={data ? `Map of ${label}` : `${label}, map not drawn yet`}
      >
        <defs>
          <pattern id={gridId} width="15" height="15" patternUnits="userSpaceOnUse">
            <path d="M15 0H0V15" className="citymap__gridline" />
          </pattern>
        </defs>

        {data && detail === 'wide' && data.wide ? (
          <WideLayer data={data} gridId={gridId} w={w} h={h} />
        ) : data ? (
          <g className="citymap__layers">
            {data.base === 'land' && <rect className="citymap__land" width={w} height={h} />}
            <path className="citymap__sea" d={data.sea} />
            <path className="citymap__land" d={data.land} />
            <path className="citymap__sea" d={data.water} fillRule="evenodd" />
            <rect width={w} height={h} fill={`url(#${gridId})`} />
            <g className="citymap__clue">
              <path className="citymap__park" d={data.parks} />
              <path className="citymap__stadium" d={data.stadiums} />
            </g>
            <path className="citymap__minor" d={data.minor} />
            <path className="citymap__rail" d={data.rail} />
            <path className="citymap__major" d={data.major} />
            {data.landmarks?.map((l) => (
              <g key={l.name} className="citymap__landmark" transform={`translate(${l.x} ${l.y})`}>
                <rect x="-6" y="-6" width="12" height="12" transform="rotate(45)" />
              </g>
            ))}
            {detail !== 'bare' &&
              placeLabels(
                (data.landmarks ?? []).map((l) => ({ ...l, text: short(detail === 'full' ? l.name : blank(l.name, hide)) })),
                w,
                h,
                data.dot,
              ).map((l) => (
                <g key={l.text} className="citymap__landmark">
                  <text x={l.tx} y={l.ty} textAnchor={l.anchor}>
                    {l.text}
                  </text>
                </g>
              ))}
            <g className="citymap__pin" transform={`translate(${data.dot[0]} ${data.dot[1]})`}>
              <circle className="citymap__halo" r="16" />
              <circle className="citymap__dot" r="7" />
            </g>
          </g>
        ) : (
          <g>
            <rect width={w} height={h} fill={`url(#${gridId})`} className="citymap__empty" />
            {!loader && (
              <text x={w / 2} y={h / 2} className="citymap__note">
                MAP NOT DRAWN YET
              </text>
            )}
          </g>
        )}
      </svg>
      {data && <figcaption className="citymap__credit">{data.attribution}</figcaption>}
    </figure>
  )
}

// Label size in map units (see .citymap__landmark text): mono, so width is easy to estimate.
const CHAR_W = 11.6
const LINE_H = 20

type Box = { x0: number; y0: number; x1: number; y1: number }
const overlaps = (a: Box, b: Box) => a.x0 < b.x1 && b.x0 < a.x1 && a.y0 < b.y1 && b.y0 < a.y1

/**
 * Puts each name next to its marker without covering another name or the pin:
 * right, left, above or below, whichever fits first. A name with nowhere to go
 * is left off (its marker still shows). Landmarks arrive most important first.
 */
function placeLabels(items: { x: number; y: number; text: string }[], w: number, h: number, dot: [number, number]) {
  const taken: Box[] = [{ x0: dot[0] - 14, y0: dot[1] - 14, x1: dot[0] + 14, y1: dot[1] + 14 }]
  const out: { text: string; tx: number; ty: number; anchor: 'start' | 'end' | 'middle' }[] = []
  for (const it of items) {
    const tw = it.text.length * CHAR_W
    const tries = [
      { tx: it.x + 13, ty: it.y + 6, anchor: 'start' as const, x0: it.x + 11 },
      { tx: it.x - 13, ty: it.y + 6, anchor: 'end' as const, x0: it.x - 13 - tw },
      { tx: it.x, ty: it.y - 14, anchor: 'middle' as const, x0: it.x - tw / 2 },
      { tx: it.x, ty: it.y + 28, anchor: 'middle' as const, x0: it.x - tw / 2 },
    ]
    for (const t of tries) {
      const box = { x0: t.x0 - 3, y0: t.ty - LINE_H + 4, x1: t.x0 + tw + 3, y1: t.ty + 5 }
      if (box.x0 < 2 || box.x1 > w - 2 || box.y0 < 2 || box.y1 > h - 2) continue
      if (taken.some((b) => overlaps(b, box))) continue
      taken.push(box)
      out.push({ text: it.text, tx: t.tx, ty: t.ty, anchor: t.anchor })
      break
    }
  }
  return out
}

/** Long landmark names run off the map; keep the first few words. */
const short = (n: string) => (n.length <= 26 ? n : n.slice(0, 25).replace(/\s+\S*$/, '') + '…')

/** The zoomed-out view: it pulls back from the close-up to show the area around. */
function WideLayer({ data, gridId, w, h }: { data: MapData; gridId: string; w: number; h: number }) {
  const v = data.wide!
  const fw = w / v.zoom
  const fh = h / v.zoom
  return (
    <g className="citymap__layers citymap__wide" style={{ '--zoom': v.zoom, transformOrigin: `${v.dot[0]}px ${v.dot[1]}px` } as CSSProperties}>
      {v.base === 'land' && <rect className="citymap__land" width={w} height={h} />}
      <path className="citymap__sea" d={v.sea} />
      <path className="citymap__land" d={v.land} />
      <path className="citymap__sea" d={v.water} fillRule="evenodd" />
      <rect width={w} height={h} fill={`url(#${gridId})`} />
      <path className="citymap__river" d={v.rivers} />
      <path className="citymap__major" d={v.roads} />
      <rect className="citymap__frame" x={w / 2 - fw / 2} y={h / 2 - fh / 2} width={fw} height={fh} />
      {v.places.map((p) => (
        <g key={p.name} className="citymap__place" transform={`translate(${p.x} ${p.y})`}>
          <circle r="3.5" />
          <text x={p.x > w / 2 ? -10 : 10} y="6" textAnchor={p.x > w / 2 ? 'end' : 'start'}>
            {p.name}
          </text>
        </g>
      ))}
      <g className="citymap__pin" transform={`translate(${v.dot[0]} ${v.dot[1]})`}>
        <circle className="citymap__halo" r="16" />
        <circle className="citymap__dot" r="7" />
      </g>
    </g>
  )
}

/** The year as a film counter: two stacked pairs, each digit rolls into place. */
export function YearRoll({ year }: { year: number }) {
  const digits = String(year).padStart(4, '0').split('').map(Number)
  const strip = [...Array(20).keys()].map((n) => n % 10)
  return (
    <div className="yearroll" role="img" aria-label={`Set in ${year}`}>
      {[0, 2].map((start) => (
        <div className="yearroll__row" key={start} aria-hidden="true">
          {digits.slice(start, start + 2).map((d, i) => (
            <span className="yearroll__digit" key={i}>
              <span
                className="yearroll__strip"
                style={{ '--to': 10 + d, '--i': start + i } as CSSProperties}
              >
                {strip.map((n, k) => (
                  <span key={k}>{n}</span>
                ))}
              </span>
            </span>
          ))}
        </div>
      ))}
    </div>
  )
}
