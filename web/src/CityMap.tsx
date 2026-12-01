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
 *   bare       streets only (the guess, before any miss)
 *   landmarks  parks, stadiums and famous places as shapes, no names
 *   wide       zoomed out, with the towns around (never the answer)
 *   full       landmarks with their names (once the place is known)
 */
export type MapDetail = 'bare' | 'landmarks' | 'wide' | 'full'

// Each map is its own chunk, fetched only when its moment is shown.
const maps = import.meta.glob<MapData>('./maps/*.json', { import: 'default' })
const W = 600
const H = 420

type Props = { momentId: string; label: string; detail?: MapDetail }

export function CityMap({ momentId, label, detail = 'full' }: Props) {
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
            {detail !== 'bare' && (
              <g className="citymap__clue">
                <path className="citymap__park" d={data.parks} />
                <path className="citymap__stadium" d={data.stadiums} />
              </g>
            )}
            <path className="citymap__minor" d={data.minor} />
            <path className="citymap__rail" d={data.rail} />
            <path className="citymap__major" d={data.major} />
            {detail !== 'bare' &&
              data.landmarks?.map((l) => (
                <g key={l.name} className="citymap__landmark" transform={`translate(${l.x} ${l.y})`}>
                  <rect x="-5" y="-5" width="10" height="10" transform="rotate(45)" />
                  {detail === 'full' && (
                    <text x={l.x > w - 160 ? -11 : 11} y="4" textAnchor={l.x > w - 160 ? 'end' : 'start'}>
                      {short(l.name)}
                    </text>
                  )}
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

/** Long landmark names run off the map; keep the first few words. */
const short = (n: string) => (n.length <= 22 ? n : n.slice(0, 21).replace(/\s+\S*$/, '') + '…')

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
          <text x={p.x > w - 140 ? -8 : 8} y="4" textAnchor={p.x > w - 140 ? 'end' : 'start'}>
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
